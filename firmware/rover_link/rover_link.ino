// ESP32-CAM: phone drive page, live video, and command link to the Mega.
//
// Creates its own Wi-Fi network (see secrets.h) and serves the drive page at
// http://192.168.4.1. Commands arrive over a WebSocket and are passed to the
// Mega as they come in, never repeated, so if the phone goes quiet the Mega's
// 300 ms timeout stops the car.
//
// Wiring: IO13 -> Mega pin 19 (RX1), and GND -> GND.
// Do not connect Mega pin 18 (TX1) here without a level shifter: it is 5 V.
#include <WiFi.h>
#include <esp_http_server.h>
#include <lwip/sockets.h>
#include "camera.h"
#include "page.h"
#include "secrets.h"

const int LINK_TX = 13;  // 16 and 17 belong to the camera board's memory
const int FLASH_LED = 4;
const uint32_t DRIVER_IDLE_MS = 1500;  // another phone may take over after this
const size_t MAX_COMMAND = 11;         // "D -100 -100"

// Only touched from the HTTP server task.
int driverFd = -1;
uint32_t lastCommand = 0;
char lastText[MAX_COMMAND + 1] = "";

void sendToMega(const char *text) {
  Serial2.print(text);
  Serial2.print('\n');
  if (strcmp(text, lastText) != 0) {
    strlcpy(lastText, text, sizeof(lastText));
    Serial.printf("-> %s\n", text);
  }
}

// Cheap filter; the Mega does the strict check.
bool looksValid(const char *text) {
  if (strcmp(text, "S") == 0) return true;
  return text[0] == 'D' && text[1] == ' ' && strspn(text + 2, "-0123456789 ") == strlen(text + 2);
}

esp_err_t reply(httpd_req_t *req, const char *text) {
  httpd_ws_frame_t frame = {};
  frame.type = HTTPD_WS_TYPE_TEXT;
  frame.payload = (uint8_t *)text;
  frame.len = strlen(text);
  return httpd_ws_send_frame(req, &frame);
}

esp_err_t handleSocket(httpd_req_t *req) {
  if (req->method == HTTP_GET) return ESP_OK;  // handshake finished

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

esp_err_t onOpen(httpd_handle_t, int fd) {
  int on = 1;
  setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, sizeof(on));
  return ESP_OK;
}

void onClose(httpd_handle_t, int fd) {
  if (fd == driverFd) {
    driverFd = -1;
    sendToMega("S");
    Serial.println("driver disconnected");
  }
  close(fd);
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

  httpd_config_t config = HTTPD_DEFAULT_CONFIG();
  config.max_open_sockets = 5;
  config.lru_purge_enable = true;
  config.recv_wait_timeout = 2;
  config.send_wait_timeout = 2;
  config.open_fn = onOpen;
  config.close_fn = onClose;
  httpd_handle_t server = NULL;
  bool web = httpd_start(&server, &config) == ESP_OK;
  if (web) {
    httpd_uri_t page = {};
    page.uri = "/";
    page.method = HTTP_GET;
    page.handler = handlePage;
    httpd_register_uri_handler(server, &page);
    httpd_uri_t socket = {};
    socket.uri = "/ws";
    socket.method = HTTP_GET;
    socket.handler = handleSocket;
    socket.is_websocket = true;
    httpd_register_uri_handler(server, &socket);
  }
  bool video = startVideoServer();
  Serial.printf("rover_link wifi=%s web=%s camera=%s psram=%s video=%s http://%s\n",
                wifi ? "ok" : "FAILED", web ? "ok" : "FAILED", camera ? "ok" : "FAILED",
                psramFound() ? "yes" : "no", video ? "ok" : "FAILED",
                WiFi.softAPIP().toString().c_str());
}

void loop() { delay(1000); }
