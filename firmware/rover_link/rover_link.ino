// IO13 drives Mega RX1 (19). Never replay commands across a link loss.
// Do not connect Mega pin 18 (TX1) here without a level shifter: it is 5 V.
#include <WiFi.h>
#include <esp_http_server.h>
#include "camera.h"
#include "page.h"
#include "secrets.h"
#include "wifi_update.h"

const int LINK_TX = 13;  // 16 and 17 belong to the camera board's memory
const int FLASH_LED = 4;
const uint32_t DRIVER_IDLE_MS = 1500;
const size_t MAX_COMMAND = 11;         // "D -100 -100"

httpd_handle_t driveServer = NULL;

// Only touched from the HTTP server task, or after that server has stopped.
int driverFd = -1;
uint32_t lastCommand = 0;
char lastText[MAX_COMMAND + 1] = "";

void sendToMega(const char *text) {
  Serial2.print(text);
  Serial2.print('\n');
  if (text[0] == 'L') return;  // the page repeats it, which would flood the log
  if (strcmp(text, lastText) != 0) {
    strlcpy(lastText, text, sizeof(lastText));
    Serial.printf("-> %s\n", text);
  }
}

bool looksValid(const char *text) {
  for (const char *fixed : {"S", "H", "L 0", "L 1"})
    if (strcmp(text, fixed) == 0) return true;
  return (text[0] == 'D' || text[0] == 'P') && text[1] == ' ' && strspn(text + 2, "-0123456789 ") == strlen(text + 2);
}

esp_err_t reply(httpd_req_t *req, const char *text) {
  httpd_ws_frame_t frame = {};
  frame.type = HTTPD_WS_TYPE_TEXT;
  frame.payload = (uint8_t *)text;
  frame.len = strlen(text);
  return httpd_ws_send_frame(req, &frame);
}

esp_err_t handleSocket(httpd_req_t *req) {
  if (req->method == HTTP_GET) return ESP_OK;

  char text[MAX_COMMAND + 1] = "";
  httpd_ws_frame_t frame = {};
  esp_err_t err = httpd_ws_recv_frame(req, &frame, 0);
  if (err != ESP_OK) return err;
  if (frame.type != HTTPD_WS_TYPE_TEXT || frame.len > MAX_COMMAND) return ESP_FAIL;
  frame.payload = (uint8_t *)text;
  err = httpd_ws_recv_frame(req, &frame, MAX_COMMAND);
  if (err != ESP_OK) return err;
  if (!looksValid(text)) return ESP_FAIL;

  int fd = httpd_req_to_sockfd(req);
  if (fd != driverFd) {
    if (driverFd != -1 && millis() - lastCommand < DRIVER_IDLE_MS) return reply(req, "busy");
    driverFd = fd;
    sendToMega("S");
    Serial.println("driver connected");
  }
  lastCommand = millis();
  sendToMega(text);
  return reply(req, "ok");
}

esp_err_t handlePage(httpd_req_t *req) {
  httpd_resp_set_type(req, "text/html; charset=utf-8");
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");
  return httpd_resp_send(req, PAGE, HTTPD_RESP_USE_STRLEN);
}

// Lets the welcome screen see that the rover is there without taking control of it.
esp_err_t handleHi(httpd_req_t *req) {
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");
  return httpd_resp_sendstr(req, "hi");
}

void onClose(httpd_handle_t, int fd) {
  if (fd == driverFd) {
    driverFd = -1;
    sendToMega("S");
    Serial.println("driver disconnected");
  }
  close(fd);
}

// httpd_stop waits for the server task, so no drive command can follow the final stop.
void stopRover() {
  httpd_stop(driveServer);
  sendToMega("S");
  httpd_stop(videoServer);
  esp_camera_deinit();
}

void setup() {
  Serial.begin(115200);
  Serial2.begin(115200, SERIAL_8N1, -1, LINK_TX);
  sendToMega("S");
  pinMode(FLASH_LED, OUTPUT);
  digitalWrite(FLASH_LED, LOW);
  bool camera = startCamera();

  WiFi.mode(WIFI_AP);
  bool wifi = WiFi.softAP(AP_SSID, AP_PASSWORD);
  WiFi.setSleep(false);
  WiFi.softAPbandwidth(WIFI_BW_HT20);  // narrower signal, less interference

  httpd_config_t config = HTTPD_DEFAULT_CONFIG();
  config.max_open_sockets = 5;
  config.lru_purge_enable = true;
  config.recv_wait_timeout = 2;
  config.send_wait_timeout = 2;
  config.open_fn = sendAtOnce;
  config.close_fn = onClose;
  bool web = httpd_start(&driveServer, &config) == ESP_OK;
  if (web) {
    httpd_uri_t page = {};
    page.uri = "/";
    page.method = HTTP_GET;
    page.handler = handlePage;
    httpd_register_uri_handler(driveServer, &page);
    httpd_uri_t hi = {};
    hi.uri = "/hi";
    hi.method = HTTP_GET;
    hi.handler = handleHi;
    httpd_register_uri_handler(driveServer, &hi);
    httpd_uri_t socket = {};
    socket.uri = "/ws";
    socket.method = HTTP_GET;
    socket.handler = handleSocket;
    socket.is_websocket = true;
    httpd_register_uri_handler(driveServer, &socket);
  }
  bool video = startVideoServer();
  startUpdates(OTA_PASSWORD, stopRover);
  if (wifi) confirmUpdate();
  Serial.printf("rover_link wifi=%s web=%s camera=%s psram=%s video=%s http://%s\n",
                wifi ? "ok" : "FAILED", web ? "ok" : "FAILED", camera ? "ok" : "FAILED",
                psramFound() ? "yes" : "no", video ? "ok" : "FAILED",
                WiFi.softAPIP().toString().c_str());
}

void loop() {
  ArduinoOTA.handle();
  delay(20);
}
