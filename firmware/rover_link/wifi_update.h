// Wi-Fi updates. partitions.csv keeps two copies of the firmware, so a failed update leaves the old one.
#pragma once
#include <ArduinoOTA.h>
#include <esp_ota_ops.h>

// Keep a new version on trial until confirmUpdate(). If it resets first, the previous version returns.
extern "C" bool verifyRollbackLater() { return true; }

inline void confirmUpdate() { esp_ota_mark_app_valid_cancel_rollback(); }

inline void startUpdates(const char *password, void (*stopRover)()) {
  static bool updating = false;
  static void (*stop)() = stopRover;
  ArduinoOTA.setHostname("roverpilot");
  ArduinoOTA.setPassword(password);
  ArduinoOTA.onStart([]() {
    updating = true;
    stop();
    Serial.println("update started");
  });
  ArduinoOTA.onError([](ota_error_t error) {
    Serial.printf("update failed: %u\n", (unsigned)error);
    // A wrong password arrives before onStart and must not interrupt driving.
    if (updating) ESP.restart();
  });
  ArduinoOTA.begin();
}
