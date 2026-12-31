// AI Thinker ESP32-CAM with OV2640.
#pragma once
#include <esp_camera.h>
#include <esp_http_server.h>
#include <lwip/sockets.h>

inline bool startCamera() {
  camera_config_t c = {};
  c.ledc_channel = LEDC_CHANNEL_0;
  c.ledc_timer = LEDC_TIMER_0;
  c.pin_d0 = 5;
  c.pin_d1 = 18;
  c.pin_d2 = 19;
  c.pin_d3 = 21;
  c.pin_d4 = 36;
  c.pin_d5 = 39;
  c.pin_d6 = 34;
  c.pin_d7 = 35;
  c.pin_xclk = 0;
  c.pin_pclk = 22;
  c.pin_vsync = 25;
  c.pin_href = 23;
  c.pin_sccb_sda = 26;
  c.pin_sccb_scl = 27;
  c.pin_pwdn = 32;
  c.pin_reset = -1;
  c.xclk_freq_hz = 20000000;
  c.pixel_format = PIXFORMAT_JPEG;
  c.jpeg_quality = 20;  // higher is smaller; large pictures stall on weak Wi-Fi
  bool psram = psramFound();
  c.frame_size = psram ? FRAMESIZE_VGA : FRAMESIZE_QVGA;
  c.fb_location = psram ? CAMERA_FB_IN_PSRAM : CAMERA_FB_IN_DRAM;
  c.fb_count = psram ? 2 : 1;
  c.grab_mode = psram ? CAMERA_GRAB_LATEST : CAMERA_GRAB_WHEN_EMPTY;
  if (esp_camera_init(&c) != ESP_OK) return false;

  // The driver caps auto gain at 8x, which is nearly black indoors at night.
  sensor_t *sensor = esp_camera_sensor_get();
  if (sensor->set_gainceiling(sensor, GAINCEILING_128X) != 0) Serial.println("camera gain cap not set");
  return true;
}

// Send small packets at once instead of waiting to group them.
inline esp_err_t sendAtOnce(httpd_handle_t, int fd) {
  int on = 1;
  setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, sizeof(on));
  return ESP_OK;
}

struct Timing {
  uint32_t total = 0, longest = 0;
  void add(uint32_t ms) {
    total += ms;
    if (ms > longest) longest = ms;
  }
};

inline esp_err_t handleFrame(httpd_req_t *req) {
  uint32_t asked = millis();
  httpd_resp_set_hdr(req, "Access-Control-Allow-Origin", "*");
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");
  camera_fb_t *frame = esp_camera_fb_get();
  uint32_t taken = millis();
  if (!frame) {
    httpd_resp_set_status(req, "503 Service Unavailable");
    return httpd_resp_sendstr(req, "no picture");
  }
  httpd_resp_set_type(req, "image/jpeg");
  size_t size = frame->len;
  esp_err_t err = httpd_resp_send(req, (const char *)frame->buf, size);
  esp_camera_fb_return(frame);

  // Average/longest ms: phone = between pictures, camera = waiting for one, send = Wi-Fi.
  static uint32_t frames = 0, started = asked, lastSent = asked;
  static Timing phone, camera, wifi;
  uint32_t sent = millis();
  phone.add(asked - lastSent);
  camera.add(taken - asked);
  wifi.add(sent - taken);
  lastSent = sent;
  if (++frames == 100) {
    Serial.printf("video %.1f fps, %u KB, phone %u/%u, camera %u/%u, send %u/%u ms\n",
                  100000.0 / (sent - started), (unsigned)(size / 1024),
                  (unsigned)(phone.total / 100), (unsigned)phone.longest,
                  (unsigned)(camera.total / 100), (unsigned)camera.longest,
                  (unsigned)(wifi.total / 100), (unsigned)wifi.longest);
    frames = 0;
    started = sent;
    phone = camera = wifi = Timing();
  }
  return err;
}

inline httpd_handle_t videoServer = NULL;

inline bool startVideoServer() {
  httpd_config_t config = HTTPD_DEFAULT_CONFIG();
  config.server_port = 81;
  config.ctrl_port += 1;  // HTTP server instances need distinct control ports.
  config.task_priority -= 1;  // Prioritize drive commands over video.
  config.max_open_sockets = 3;
  config.lru_purge_enable = true;
  config.send_wait_timeout = 2;
  config.open_fn = sendAtOnce;
  if (httpd_start(&videoServer, &config) != ESP_OK) return false;
  httpd_uri_t frame = {};
  frame.uri = "/frame";
  frame.method = HTTP_GET;
  frame.handler = handleFrame;
  return httpd_register_uri_handler(videoServer, &frame) == ESP_OK;
}
