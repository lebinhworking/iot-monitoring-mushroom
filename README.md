# 🌱 Hệ thống IoT Giám Sát Trang Trại Nấm (Flutter + ESP8266 + Firebase)

## 🧠 Tổng quan  
Dự án mô phỏng và triển khai **hệ thống IoT giám sát môi trường nuôi trồng nấm**, gồm:
- Cảm biến **nhiệt độ, độ ẩm, ánh sáng, chất lượng không khí, độ ẩm đất**  
- **ESP8266** làm bộ xử lý trung tâm, đọc dữ liệu cảm biến và gửi lên **Firebase Realtime Database**  
- Ứng dụng **Flutter** hiển thị dữ liệu realtime, điều khiển thiết bị (quạt, phun sương) hoặc chuyển chế độ **Auto/Manual**
- **Python simulator** dùng để test realtime khi chưa có phần cứng thật

---

## 🧩 Kiến trúc hệ thống  
```
[Sensors] → [ESP8266] ⇄ [Firebase Realtime Database] ⇄ [Flutter App]
                                       ↑
                                 [Python Simulator]
```

---

## ⚙️ Thành phần chính

| Thành phần | Chức năng | Công nghệ |
|-------------|------------|------------|
| **ESP8266 + Sensors** | Thu thập dữ liệu thực tế | Arduino IDE / C++ |
| **Firebase Realtime DB** | Lưu trữ dữ liệu realtime, đồng bộ với app | Firebase |
| **Flutter App** | Hiển thị dữ liệu, điều khiển thiết bị, chế độ Auto/Manual | Flutter/Dart |
| **Python Simulator** | Mô phỏng cảm biến khi test, đẩy dữ liệu lên Firebase | Python + Firebase Admin SDK |

---

## 📱 Ứng dụng Flutter

### 🔹 Tính năng:
- Hiển thị realtime các thông số môi trường: nhiệt độ, độ ẩm, ánh sáng, chất lượng không khí, độ ẩm đất  
- **Auto Mode:** app tự động bật/tắt relay dựa theo ngưỡng  
- **Manual Mode:** người dùng điều khiển thủ công  
- Cảnh báo khi nhiệt độ quá cao hoặc độ ẩm quá thấp  

**Cấu trúc chính:**
```
lib/
 ├─ main.dart
 ├─ firebase_options.dart
 └─ ...
```

---

## 🧠 Python Simulator (Giả lập cảm biến)

📍 **Mục đích:** test app và Firebase mà *không cần phần cứng thật*  
Mỗi 5 giây, script tạo giá trị random trong ngưỡng an toàn, gửi lên Firebase node `iotData`.

**Ví dụ node Firebase:**
```json
{
  "iotData": {
    "temperature": 26.5,
    "humidity": 60,
    "light": 350,
    "airQuality": 40,
    "soilMoisture": 70,
    "autoMode": false,
    "fanOn": false,
    "mistOn": true
  }
}
```

**Chạy giả lập:**
```bash
python simulator.py
```

---

## 🔌 ESP8266 (Bản thật)

### 🧾 Cảm biến sử dụng:
- DHT11 – Nhiệt độ & độ ẩm  
- MQ-135 – Chất lượng không khí  
- LDR – Cảm biến ánh sáng  
- Soil Moisture Sensor – Độ ẩm đất  

ESP8266 đọc dữ liệu và **push lên Firebase:**
```cpp
Firebase.setFloat("iotData/temperature", temperature);
Firebase.setFloat("iotData/humidity", humidity);
Firebase.setFloat("iotData/light", light);
Firebase.setFloat("iotData/airQuality", airQuality);
Firebase.setFloat("iotData/soilMoisture", soil);
```

---

## 📊 Diagram hệ thống  
🖼️ File: `diagram.png`  
(hiển thị kiến trúc hệ thống, có cả simulator, firebase và app Flutter)

---

## 🚀 Cách triển khai

### 1️⃣ Cấu hình Firebase
- Tạo project Firebase  
- Kích hoạt **Realtime Database**  
- Copy file `google-services.json` vào thư mục `android/app/` của Flutter  

### 2️⃣ Chạy App Flutter
```bash
flutter pub get
flutter run
```

### 3️⃣ Chạy mô phỏng Python
```bash
python simulator.py
```

---

## 💡 Hướng phát triển
- Thêm cảnh báo qua Telegram/email  
- Giao diện dashboard web  
- Tích hợp AI/ML để dự đoán điều kiện môi trường tối ưu  

---

## 🧑‍💻 Tác giả  
**Họ tên:** Lê Bình

**Vai trò:** Lập trình viên Flutter    

---

⭐ *Dự án được thực hiện nhằm phục vụ mục tiêu học tập và nghiên cứu IoT thực tế.*
