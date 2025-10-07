/* iot_esp8266.ino
   ESP8266 NodeMCU with DHT11, MQ-135 (A0), BH1750 (I2C), 2 Relays.
   Syncs with Firebase Realtime Database node: /iotData
   Author: assistant (adapt for your project)
*/

#include <ESP8266WiFi.h>
#include <ESP8266HTTPClient.h>
#include <WiFiClientSecureBearSSL.h>
#include <ArduinoJson.h>

#include <DHT.h>
#include <Wire.h>
#include <BH1750.h>

// --------- CONFIG ----------
const char* WIFI_SSID = "YOUR_SSID";
const char* WIFI_PASS = "YOUR_PASS";

// Firebase
const char* FIREBASE_URL = "https://your-project-id.firebaseio.com/iotData.json"; 

// Pins
#define DHTPIN D5           // Data pin DHT11 (GPIO14)
#define DHTTYPE DHT11
#define MQ135_PIN A0        // analog pin (A0)
#define RELAY_FAN_PIN D6    // GPIO12
#define RELAY_MIST_PIN D7   // GPIO13

// Thresholds (match app)
const float TEMP_HIGH = 35.0;
const float TEMP_LOW  = 30.0;
const float HUMID_LOW = 30.0;
const float HUMID_HIGH= 45.0;

// Update interval (ms)
const unsigned long UPDATE_INTERVAL = 3000;

// ---------- objects ----------
DHT dht(DHTPIN, DHTTYPE);
BH1750 lightMeter;

unsigned long lastUpdate = 0;

// state variables
bool autoMode = false;
bool fanOn = false;
bool mistOn = false;

void setup() {
  Serial.begin(115200);
  delay(100);

  // Pins
  pinMode(RELAY_FAN_PIN, OUTPUT);
  pinMode(RELAY_MIST_PIN, OUTPUT);
  digitalWrite(RELAY_FAN_PIN, LOW); // assuming LOW = off (depends on relay module)
  digitalWrite(RELAY_MIST_PIN, LOW);

  // sensors
  dht.begin();
  Wire.begin(D2 /*SDA*/, D1 /*SCL*/); // SDA -> D2(GPIO4), SCL -> D1(GPIO5)
  if (!lightMeter.begin()) {
    Serial.println("BH1750 init failed");
  } else {
    Serial.println("BH1750 begun");
  }

  // WiFi
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  Serial.printf("Connecting to %s", WIFI_SSID);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nWiFi connected!");
  Serial.print("IP: "); Serial.println(WiFi.localIP());
}

float readMQ135() {
  // Basic analog read. MQ-135 requires calibration and mapping to ppm.
  int raw = analogRead(MQ135_PIN);
  // Map raw (0-1023) to 0-500 scale as rough AQI-ish value (tweak as needed)
  float val = map(raw, 0, 1023, 0, 500);
  return val;
}

void writeRelaysToHardware(bool fan, bool mist) {
  // adjust if your relay is active LOW/active HIGH
  digitalWrite(RELAY_FAN_PIN, fan ? HIGH : LOW);
  digitalWrite(RELAY_MIST_PIN, mist ? HIGH : LOW);
}

bool fetchRemoteState() {
  // GET https://.../iotData.json
  if (WiFi.status() != WL_CONNECTED) return false;

  // Use secure client but skip cert verification for dev
  std::unique_ptr<BearSSL::WiFiClientSecure> client(new BearSSL::WiFiClientSecure);
  client->setInsecure();

  HTTPClient https;
  if (https.begin(*client, FIREBASE_URL)) {
    int httpCode = https.GET();
    if (httpCode == HTTP_CODE_OK) {
      String payload = https.getString();
      // parse JSON
      StaticJsonDocument<512> doc;
      DeserializationError err = deserializeJson(doc, payload);
      if (!err) {
        // read values if exist
        if (doc.containsKey("autoMode")) autoMode = doc["autoMode"];
        if (doc.containsKey("fanOn")) fanOn = doc["fanOn"];
        if (doc.containsKey("mistOn")) mistOn = doc["mistOn"];
        https.end();
        return true;
      } else {
        Serial.println("JSON parse error");
      }
    } else {
      Serial.printf("HTTP GET failed, code: %d\n", httpCode);
    }
    https.end();
  } else {
    Serial.println("Unable to begin HTTPS");
  }
  return false;
}

bool pushStateToFirebase(float temp, float humid, float lux, float airVal, bool autoM, bool fan, bool mist) {
  if (WiFi.status() != WL_CONNECTED) return false;

  // prepare JSON
  StaticJsonDocument<256> doc;
  doc["temperature"] = temp;
  doc["humidity"] = humid;
  doc["light"] = lux;
  doc["airQuality"] = airVal;
  doc["autoMode"] = autoM;
  doc["fanOn"] = fan;
  doc["mistOn"] = mist;

  String out;
  serializeJson(doc, out);

  std::unique_ptr<BearSSL::WiFiClientSecure> client(new BearSSL::WiFiClientSecure);
  client->setInsecure();

  HTTPClient https;
  // note: using PATCH would partially update; Firebase supports PATCH via HTTP method "PATCH"
  // But HTTPClient doesn't have PATCH easily; we can POST to .json? Or use PUT to update whole node.
  if (https.begin(*client, FIREBASE_URL)) {
    https.addHeader("Content-Type", "application/json");
    int httpCode = https.PUT(out); // will replace node iotData with provided fields
    if (httpCode == HTTP_CODE_OK || httpCode == HTTP_CODE_NO_CONTENT) {
      https.end();
      return true;
    } else {
      Serial.printf("HTTP PUT failed: %d\n", httpCode);
    }
    https.end();
  } else {
    Serial.println("HTTPS begin failed");
  }
  return false;
}

void loop() {
  unsigned long now = millis();
  if (now - lastUpdate < UPDATE_INTERVAL) return;
  lastUpdate = now;

  // Step 1: fetch remote mode/relay state
  fetchRemoteState(); // updates autoMode, fanOn, mistOn if keys exist

  // Step 2: read sensors
  float humidity = dht.readHumidity();
  float temperature = dht.readTemperature(); // Celsius
  if (isnan(temperature) || isnan(humidity)) {
    Serial.println("DHT read failed");
    // keep previous values? continue anyway
  }

  float mqVal = readMQ135();      // rough air quality number
  float lux = lightMeter.readLightLevel(); // BH1750 returns lux as float

  // Step 3: if in auto mode, apply logic to compute fanOn/mistOn
  if (autoMode) {
    // Fan hysteresis
    if (temperature > TEMP_HIGH) fanOn = true;
    else if (temperature < TEMP_LOW) fanOn = false;

    // Mist hysteresis
    if (humidity < HUMID_LOW) mistOn = true;
    else if (humidity > HUMID_HIGH) mistOn = false;
  } else {
    // manual mode: fanOn & mistOn should be read from remote (already fetched)
  }

  // Step 4: apply to hardware relays
  writeRelaysToHardware(fanOn, mistOn);

  // Step 5: push data to Firebase
  bool ok = pushStateToFirebase(temperature, humidity, lux, mqVal, autoMode, fanOn, mistOn);
  if (ok) {
    Serial.println("Pushed to Firebase.");
  } else {
    Serial.println("Push failed.");
  }

  // debug print
  Serial.printf("T: %.2f C, H: %.2f %%, Lux: %.2f, AQ: %.1f, auto:%d, fan:%d, mist:%d\n",
                temperature, humidity, lux, mqVal, autoMode, fanOn, mistOn);
}
