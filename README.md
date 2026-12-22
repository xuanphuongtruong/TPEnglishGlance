# TPEnglishGlance

App Flutter (iOS + Android) hiện từ tiếng Anh trên màn khóa, đổi mỗi 30 giây, có nút nghe phát âm.
Yêu cầu và trạng thái từng mục: `../specLeanEnglish.md`.

| Phần | Ở đâu |
|---|---|
| Thuật toán chọn từ (bản chuẩn) | `lib/core/schedule.dart` |
| Bản Kotlin / Swift cùng thuật toán | `GlanceCore.kt`, `ios/Shared/GlanceCore.swift` |
| Service, thông báo, widget, hình nền Android | `android/app/src/main/kotlin/com/thuphuc/tpenglishglance/` |
| Widget màn khóa iOS | `ios/GlanceWidget/`, `ios/Shared/` |
| Kho từ | `tool/data/*.txt` → `assets/words.json` |

## Chạy và kiểm tra

    flutter run
    flutter test
    cd android; .\gradlew :app:testDebugUnitTest

Sửa `schedule.dart` thì phải sửa cả bản Kotlin và Swift, rồi tạo lại số liệu đối chiếu:
đặt biến môi trường `UPDATE_GOLDEN=1` và chạy `flutter test test/schedule_test.dart`.

## Thêm từ

Thêm dòng vào `tool/data/*.txt` (định dạng ghi ở đầu `tool/build_words.py`), rồi:

    python tool/build_words.py <đường dẫn cmudict.dict>

Script tự thêm phiên âm Mỹ, báo lỗi nếu trùng từ, thiếu cột hoặc câu ví dụ không chứa từ đó.
`cmudict.dict` lấy từ https://github.com/cmusphinx/cmudict

## Trước khi phát hành

1. AdMob: tạo app mới, thay ID thử nghiệm ở 3 chỗ:
   - App ID Android: `admobAppId=...` trong `android/gradle.properties`
   - App ID iOS: `ADMOB_APP_ID` trong `ios/Flutter/Debug.xcconfig` và `Release.xcconfig`
   - Đơn vị quảng cáo: `--dart-define=ADMOB_BANNER_ANDROID=...`, `ADMOB_INTER_ANDROID`, `ADMOB_BANNER_IOS`, `ADMOB_INTER_IOS`
2. Tạo sản phẩm mua một lần (non-consumable) `com.thuphuc.tpenglishglance.removeads`, giá 9,99 USD, trên cả hai cửa hàng.
3. Android: tạo keystore và `android/key.properties`. Chưa có file này thì bản release ký bằng khóa debug, không đăng được.
4. Google Play: khai báo foreground service loại `specialUse`, kèm video minh họa.
5. iOS: làm theo mục "Build iOS trên Codemagic" bên dưới.

## Build iOS trên Codemagic

### Bước 1: `ios-check` (chưa cần tài khoản Apple)

1. Tạo repo **private** trên GitHub, ví dụ `tpenglishglance`, để trống (không thêm README).
2. Đẩy mã lên:

       git remote add origin https://github.com/<tài khoản>/tpenglishglance.git
       git push -u origin main

3. codemagic.io → Add application → chọn repo → Flutter App → dùng `codemagic.yaml`.
4. Start new build → nhánh `main` → workflow `ios-check`.

Hỏng ở bước nào thì chép log của bước đó. Bước "Kiểm tra nhanh mã Swift của widget" chạy trước để lỗi Swift hiện ra sớm.

### Bước 2: `ios-testflight` (sau khi `ios-check` xanh)

1. developer.apple.com → Identifiers:
   - App Group `group.com.thuphuc.tpenglishglance`
   - App ID `com.thuphuc.tpenglishglance`, bật App Groups và chọn nhóm trên
   - App ID `com.thuphuc.tpenglishglance.widget`, cũng bật App Groups và chọn nhóm trên
2. Profiles: tạo 2 profile loại **App Store** (Distribution), mỗi App ID một cái. Tạo **sau** khi bật App Groups;
   đổi quyền của App ID thì phải tạo lại profile.
3. App Store Connect → Apps → tạo app mới với bundle id `com.thuphuc.tpenglishglance`.
4. Codemagic → Code signing identities: có chứng chỉ Distribution và cả 2 profile ở trên.
   Khóa App Store Connect tên `codemagic_app_store_key`, trùng tên trong `codemagic.yaml`.
5. Chạy `ios-testflight`, rồi cài qua app TestFlight.

### Bước 3: thử trên iPhone

1. Mở app một lần, rồi thêm widget chữ nhật (và widget trên dòng ngày) ở màn khóa.
2. **Để màn hình sáng 2–3 phút, bấm giờ xem từ có đổi đúng 30 giây không.** Đây là điểm rủi ro lớn nhất của bản iOS.
3. Bấm 🔊 khi ổ khóa đã mở (Face ID nhận mặt) và khi còn khóa.
4. Widget chỉ hiện từ mẫu "borrow" dù đã mở app: App Group chưa có trong profile.
