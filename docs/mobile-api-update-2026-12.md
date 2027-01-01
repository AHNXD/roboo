# تحديث التطبيق على واجهة الموبايل الجديدة (28 كانون الأول 2026)

تاريخ التنفيذ: 31 كانون الأول 2026، على فرع `takeover`، بدون commit.
المصدر: ملف الباك `roboo-mobile-api.md` (قائمة "Flutter work list").
القرارات غير البديهية مسجّلة في `docs/decisions.md` (من D43 إلى D52).

## الحالة باختصار

- كل بنود القائمة نُفّذت، الإلزامية والاختيارية.
- `flutter analyze`: صفر مشاكل.
- `flutter test`: 151 اختبار ناجح (منها 45 جديد).
- `flutter build apk --debug`: ينجح، أي أن تعديل `MainActivity.kt` يُبنى بلا أخطاء.
- لم يُضف أي package جديد.
- التغييرات: 68 ملف معدّل و 21 ملف جديد (منها 7 ملفات اختبار).

## قبل التجربة: انتبه لهذه النقاط

1. **السيرفر الحقيقي (production) لا يشغّل هذه النسخة بعد** حسب ملف الباك. جرّب على سيرفر الباك المحلي حتى يُخبرك أنه نُشر.
2. **التطبيق يتصل عبر HTTPS فقط** (`Urls.baseUrl` ثابت على `https://`، وأندرويد يمنع HTTP العادي). لذلك عنوان الباك المحلي `http://10.0.2.2:8000` لن يعمل كما هو. الحل: افتح نفقاً بـ HTTPS إلى `localhost:8000` (مثل `cloudflared` أو `ngrok`)، ثم:
   ```bash
   flutter run --dart-define=API_HOST=<اسم-النفق-بدون-https>
   ```
   لم أغيّر `baseUrl` لأن تغييره يحتاج موافقتك حسب `CLAUDE.md`.
3. **كل حساب طالب يرتبط بأول جهاز يسجّل الدخول منه.** إذا جرّب شخصان، فليستعمل كل واحد حساباً مختلفاً (`student1@robooq.com` و `student2@robooq.com`)، أو يفكّ المدير الربط من لوحة التحكم.
4. **iOS لم يُجرّب.** الكود مكتوب لـ iOS (معرّف الجهاز في Keychain) لكن لا يوجد توقيع Xcode هنا.

## 1. معرّف الجهاز ونقل الحساب إلى هذا الجهاز

**المطلوب:** إرسال `X-Device-Id` مع كل طلب، والتعامل مع `auth.device_mismatch` و `auth.app_update_required`، وشاشة نقل الحساب من خطوتين.

**ما تم:**
- كل طلب يحمل الآن الهيدر `X-Device-Id`.
  - أندرويد: قيمة `ANDROID_ID`، تُقرأ عبر قناة `roboo/device` في `MainActivity.kt`. تبقى نفسها بعد حذف التطبيق وتثبيته من جديد.
  - iOS: UUID يُنشأ مرة واحدة ويُحفظ في Keychain، ويبقى بعد حذف التطبيق.
  - إذا فشل المصدران: معرّف عشوائي محفوظ في SharedPreferences.
- يُقرأ المعرّف مرة واحدة عند تشغيل التطبيق (`main.dart`) قبل أي طلب.
- **عند تسجيل الدخول** (إيميل أو Google) أو التسجيل أو استعادة كلمة المرور: إذا ردّ السيرفر بـ `auth.device_mismatch` تظهر نافذة "هذا الحساب مربوط بجهاز آخر" مع زر "نقل الحساب إلى هذا الجهاز".
- **شاشة نقل الحساب** (جديدة):
  - الخطوة 1: الإيميل وكلمة المرور، ثم `POST auth/device/change-request`، فيرجع `challenge`.
  - الخطوة 2: رمز من 6 أرقام يصل بالإيميل، ثم `POST auth/device/change`، فيرجع token جديد ويدخل الطالب.
  - فيها زر "إعادة الإرسال" مع عدّاد، ويُحترم `Retry-After` عند `429`.
  - رسالة `auth.device_change_limit` (مرة كل 30 يوماً) تظهر مترجمة.
- **أثناء الاستخدام** (طلب بعد تسجيل الدخول يرجع `device_mismatch`): تُمسح الجلسة، ثم تفتح شاشة الدخول وفوقها شاشة نقل الحساب والإيميل معبّأ. هذا استثناء مقصود من قاعدة "403 لا يسجّل الخروج" (D45)، لأن الـ token لم يعد صالحاً على هذا الجهاز أصلاً.
- `auth.app_update_required`: صفحة كاملة تقول "حدّث التطبيق" (D47). عملياً لن تظهر، لأن التطبيق يرسل المعرّف دائماً.
- استعادة كلمة المرور مع `data.device_blocked` (بند اختياري): تظهر رسالة "تم تغيير كلمة المرور، لكن هذا الحساب مربوط بجهاز آخر" مع عرض نقل الحساب، ولا تُحفظ أي جلسة.

**الملفات:**
- جديدة: `lib/core/device/device_identity.dart`، `lib/features/auth/data/repos/device_change_repo/` (الواجهة + التنفيذ)، `lib/features/auth/presentation/view-model/move_device_cubit/`، `lib/features/auth/presentation/views/move-device/move_device_screen.dart` و `move_device_dialog.dart`.
- معدّلة: `android/app/src/main/kotlin/sy/techtoc/roboo/MainActivity.kt` (قناة `androidId`، وليس إعدادات build)، `api_services.dart` (الهيدر)، `urls.dart` (الرابطان الجديدان)، `auth_interceptor.dart` (الرابطان ضمن روابط الدخول، فـ 401 فيهما تعني "كلمة مرور خاطئة" وليست طرداً)، `login_cubit` / `login_state` (حالة `LoginDeviceMismatch`)، `login_screen.dart`، `register_cubit` / `register_state` / `register_verification_screen.dart`، `reset_password_repo_iplm.dart`، `reset_password_cubit` / `state`، `forget_password_screen.dart`، `services_locater.dart`، `routs.dart`، `main.dart`.

## 2. FCM token مع كل تسجيل دخول

**ما وجدته:** الكود كان يرسل `fcm_token` أصلاً مع الدخول بالإيميل وGoogle والتسجيل، ويحدّثه عندما يغيّره Firebase، ويمسحه عند تسجيل الخروج.

**ما أضفته:** دالة واحدة `openAppAfterSignIn` (`lib/features/auth/presentation/views/widgets/after_sign_in.dart`) تُستدعى بعد **كل** طرق الدخول: الإيميل، Google، تفعيل الحساب بالرمز، استعادة كلمة المرور، ونقل الجهاز. تقوم بأمرين:
- تزامن الـ token (`FcmTokenSync.syncIfNeeded`).
- اختيار الشاشة التالية: "أكمل بياناتك" أو الرئيسية.

## 3. إزالة دخول المعلم وشاشاته

لا يوجد شيء لإزالته: التطبيق لم يكن فيه وضع معلم أصلاً. كلمة "teacher" موجودة فقط في تسميات ملاحظات المعلم على الوظائف (D48).

## 4. التسجيل: تاريخ الميلاد والجنس، وبعد Google أيضاً

- شاشة التسجيل كانت تطلبهما أصلاً.
- بعد دخول Google (أو أي دخول) إذا رجع `profile_complete: false` تفتح شاشة "أكمل بياناتك" (البند التالي).

## 5. شاشة "أكمل بياناتك"

- جديدة: `lib/features/app/profile/presentation/view/complete_profile_screen.dart`.
- تفتح في حالتين:
  - بعد الدخول إذا كان `profile_complete: false`، ومنها أيضاً فحص الجلسة في شاشة البداية.
  - عند أي `403 profile.incomplete` أثناء الاستخدام.
- تسأل فقط عن الحقول الناقصة في `missing_fields` (`name`, `birthdate`, `gender`)، وتحفظها عبر "Update Profile" (`ProfileRepo.completeProfile`، يرسل الحقول غير الفارغة فقط).
- إذا بقي حقل ناقص بعد الحفظ، تسأل عنه أيضاً.
- النموذج `LoginUserModel` و `ProfileUserModel` يقرآن `profile_complete` و `missing_fields`. الاستجابات القديمة التي لا تحويهما تُعتبر مكتملة.

## 6. الملف الشخصي: طلب التعديل بانتظار الموافقة

- `profile.change_requested`: رسالة "تم إرسال التعديل للمراجعة" بدل "تم الحفظ".
- `pending_change` (نموذج جديد `pending_profile_change_model.dart`): لافتة برتقالية في شاشة تعديل الملف (`pending_change_banner_widget.dart`) تعرض القيم المطلوبة (الاسم، الاسم بالعربي، تاريخ الميلاد، الجنس، الصورة) إلى أن يقرّر المدير.
- إشعار `profile_change`: يعيد تحميل الملف إذا كانت الشاشة مفتوحة، وعند الضغط عليه تفتح شاشة الملف.
- الملفات: `profile_model.dart`، `profile_repo.dart` و `_impl.dart`، `profile_cubit.dart`، `edit_profile_screen.dart`.

## 7. شاشة الصيانة

- جديدة: `lib/features/shared/maintenance/presentation/view/maintenance_screen.dart`.
- تظهر في حالتين:
  - عند بدء التشغيل، إذا كان `maintenance_mode: true` في `GET settings`.
  - عند أي `503 app.maintenance` من أي طلب.
- تعرض رسالة السيرفر بلغة التطبيق (`message_ar` أو `message`)، وزر "إعادة المحاولة" يعيد فحص `settings`. إذا انتهت الصيانة يعود التطبيق إلى شاشة البداية.
- **لا تسجّل الخروج**، ولا يمكن الرجوع منها بزر الرجوع.
- البنية: `lib/core/Api_services/app_gate_interceptor.dart` يلتقط الردود العامة (الصيانة، الجهاز، الملف الناقص)، و `lib/core/app_gate/app_gate.dart` ينفّذ التنقّل. الشاشة التي أرسلت الطلب تبقى في حالة خطأ عادية تحتها (D46).
- معدّلة: `app_settings_model.dart` (`maintenance_mode`, `maintenance_message`, `maintenance_message_ar`)، `app_settings_holder.dart`، `splash_screen.dart` (لا تتنقّل إذا كانت شاشة الصيانة أو الجهاز ظاهرة)، `token_cubit` / `token_state` (حالة `TokenBlocked`).

## 8. أخطاء تسجيل الدخول

- كلمة مرور خاطئة (`401 auth.invalid_credentials`): رسالة ثابتة "البريد الإلكتروني أو كلمة المرور غير صحيحة" (كانت موجودة).
- حساب موقوف (`403 auth.account_deactivated`): "تم إيقاف هذا الحساب" (ترجمة جديدة).
- كثرة المحاولات (`429`): رسالة مترجمة.

## 9. الاختبارات (Quizzes)

- `403 quiz.locked`: "هذا الاختبار متاح للمشتركين بالدورة".
- `question.media`: صورة أو فيديو فوق الإجابات. الضغط يفتح الصورة بملء الشاشة أو يشغّل الفيديو. النموذج المشترك `lib/core/models/question_media_model.dart` والعنصر `lib/core/widgets/media_preview_widget.dart`.
- صارت شاشة السؤال قابلة للتمرير حتى لا تخرج الإجابات عن الشاشة مع الصورة.
- `404`: "هذا العنصر لم يعد متاحاً" ثم رجوع.
- الملفات: `question_model.dart`، `quiz_cubit` / `quiz_state`، `quiz_screen.dart`.

## 10. الوظائف (Homework)

- `per_question: true` مع أنواع الإجابة الأربعة لكل سؤال (`mcq`, `text`, `image`, `video`).
- سؤال كتابي متاح في كل الأنواع.
- `question.media` فوق كل سؤال.
- ملفات المعلم (`attachments` على الوظيفة) تظهر في قسم "ملفات المعلم".
- تسليم عدة ملفات (`files[]`، حتى 6) مع زر "إضافة ملف آخر".
- الإرسال multipart بالشكل:
  - `answers[i][question_id]`
  - `answers[i][option_id]` أو `answers[i][text]` أو `answers[i][file]`
- إذا كانت كل الأسئلة اختيار من متعدد، تُرسل كـ JSON عادي كما يطلب الباك.
- الصور والفيديوهات المرفوعة تظهر داخل الصفحة. الفيديو قيد المعالجة (`hls_url` فارغ) يظهر عليه "جارٍ معالجة الفيديو...".
- زر "تسليم مرة أخرى" يظهر فقط إذا كان التسليم لم يُصحَّح ولم يُرجَع (`corrected`/`returned`)، ولم ينتهِ الموعد.
- ملف مرفوض النوع (422): رسالة التطبيق "نوع هذا الملف غير مسموح" بدل نص السيرفر.
- `404`: رسالة ثم رجوع.
- الملفات: `homework_model.dart`، `homework_question_model.dart`، `homework_submission_model.dart`، `homework_repo.dart` و `_impl.dart`، `homework_details_cubit` / `state`، `homework_details_screen.dart`.

## 11. المدرسة

- يُعاد تحميل التسجيل عند رجوع التطبيق من الخلفية.
- `is_paused`: "تم إيقاف اشتراكك في المدرسة مؤقتاً".
- `is_enrolled: false`: تبقى شاشة "انضم برمز الصف" الموجودة. أبقيت المدخل في القائمة الجانبية، وإلا لن يبقى للطالب طريق لإدخال الرمز (D49).
- الملفات: `enrollment_model.dart`، `my_school_cubit` / `state`، `my_school_screen.dart`.

## 12. فتح الإشعارات على الشاشة الصحيحة

- جديد: `lib/core/notification_services/notification_router.dart`.

| نوع الإشعار | يفتح |
|---|---|
| `new_course` | الدورة |
| `new_quiz` | الاختبار |
| `new_product` | المنتج |
| `new_homework`, `homework_graded` | الوظيفة |
| `order_status` | الطلب |
| `feedback_reply` | نافذة سفلية فيها رد الإدارة |
| `profile_change` | الملف الشخصي (ويعيد تحميله) |
| `admin_broadcast` | رابطه (دورة، اختبار، منتج، `gallery_id`، `screen`)، أو قائمة الإشعارات إن لم يكن له رابط |

- الأنواع غير المعروفة تُتجاهل.
- الضغط على إشعار فتح التطبيق ينتظر حتى تظهر الشاشة الرئيسية ثم يفتح.
- الإشعار المحلي (والتطبيق مفتوح) يفتح الشاشة نفسها عند الضغط.
- `gallery_id` يفتح تبويب الأخبار، لأنه لا توجد شاشة تفاصيل معرض (D50).
- معدّلة: `notification.dart`، `main_screen.dart`، `notifications_screen.dart`.

## 13. عنصر محذوف أو مخفي (404)

- الدورة، الدرس، الاختبار، الوظيفة: "هذا العنصر لم يعد متاحاً" ثم رجوع.
- الدرس يرجع أيضاً إذا ردّ "تمّت المشاهدة" بـ 404.
- الملفات: `course_details_cubit` / `state`، `course_details_screen_screen.dart`، `lesson_player_cubit` / `state`، `video_player_screen.dart`.

## 14. تغيير كلمة المرور و 429

- عند `429` يبدأ عدّاد بالمدة الموجودة في `Retry-After`، ويُعطّل زر "إرسال الرمز" و "إعادة الإرسال" حتى ينتهي.
- العدّاد يعرض الآن `mm:ss` لأن المدة قد تكون دقائق (D52).
- الملفات: `profile_password_cubit` / `state`، `change_password_screen.dart`، `lib/core/utils/resend_countdown.dart`.

## البنود الاختيارية

- **تصنيف الشكوى والرد:** اختيار التصنيف (عام، دورة، منتج، اختبار) في شاشة الشكاوى، ويُرسل `category`. النموذج يقرأ `reply` و `replied_at`، ورد الإدارة يصل عبر إشعار `feedback_reply`. الملفات: `feedback_request_model.dart`، `feedback_response_model.dart`، `feedback_cubit.dart`، `complaints_screen.dart`.
- **"آخر تحديث" في سياسة الخصوصية والشروط:** التاريخ بصيغة `yyyy/mm/dd` فوق النص (كان نصاً خاماً تحته). الملف: `legal_html_content_widget.dart`.
- **حد حجم الصورة 50 MB:** لم يكن في التطبيق أي فحص للحجم من جهة الموبايل. صُحّح تعليق قديم فقط.
- **`device_blocked` بعد استعادة كلمة المرور:** منفّذ (البند 1).

## الأخطاء العامة (تغيير مشترك)

- `lib/core/errors/failuer.dart`: أنواع أخطاء جديدة، كلها ترث من `ServerFailure` حتى لا يتأثر أي كود قديم:
  - `NotFoundFailure`
  - `DeviceMismatchFailure`
  - `AppUpdateRequiredFailure`
  - `ProfileIncompleteFailure` (مع `missingFields`)
  - `RateLimitedFailure` (مع `retryAfter`)
  - `MaintenanceFailure`
- `lib/core/errors/error_handler.dart`:
  - `403` يميّز رسائل الجهاز والملف الناقص.
  - `404` صار `NotFoundFailure`.
  - `429` يقرأ `Retry-After`.
  - `503 app.maintenance` صار `MaintenanceFailure`.
  - `400` صار يحتفظ برسالة السيرفر.

## الترجمات

أُضيف 48 مفتاحاً إلى `assets/lang/en.json` و `assets/lang/ar.json` معاً، منها:
- كل مفاتيح السيرفر في جدول الملف (`auth.*`, `quiz.locked`, `profile.incomplete`, `profile.change_requested`, `app.maintenance`) بالنص العربي المكتوب في ملف الباك.
- نصوص الشاشات الجديدة.

اختبار `localization_files_test.dart` يتأكد أن الملفين فيهما المفاتيح نفسها.

## الاختبارات الجديدة

| الملف | ماذا يغطي |
|---|---|
| `test/core/error_handler_contract_test.dart` | 403 بأنواعها، 404، 429 مع `Retry-After`، 503 صيانة |
| `test/core/app_gate_interceptor_test.dart` | إرسال `X-Device-Id`، الصيانة لا تسجّل الخروج، `device_mismatch` عند الدخول يبقى لشاشة الدخول، `profile.incomplete` |
| `test/core/device_identity_test.dart` | المعرّف يُقرأ مرة، البديل ثابت للتثبيت، شكل UUID |
| `test/features/auth/device_change_repo_test.dart` | خطوتا نقل الجهاز، كلمة مرور خاطئة، حد 30 يوماً، `device_blocked` بعد الاستعادة |
| `test/features/auth/move_device_cubit_test.dart` | تسلسل الخطوتين، إعادة الإرسال، رسالة الخطأ، الانتظار |
| `test/features/auth/login_cubit_test.dart` | (إضافة) حساب على جهاز آخر |
| `test/features/app/my-school/homework_submit_repo_test.dart` | شكل الـ multipart، حد 6 ملفات، رسالة الملف المرفوض |
| `test/features/contract_models_test.dart` | `media`، `pending_change`، `profile_complete`، نوع إجابة الوظيفة، ملفات كل سؤال، `is_paused`، الصيانة، توجيه الإشعارات |

`test/helpers/fake_http.dart` صار يقبل headers في الرد (لاختبار `Retry-After`).

## ما يحتاج متابعة منك أو من الباك

1. **التجربة على سيرفر حقيقي:** لم أجرّب أي طلب على سيرفر، لأن السيرفر الحقيقي لا يشغّل هذه النسخة، والمحلي يحتاج HTTPS (انظر أول الملف).
2. **iOS:** يحتاج تجربة على جهاز حقيقي. معرّف Keychain يجب أن يبقى بعد حذف التطبيق وإعادة تثبيته.
3. **شكل `attachments` للمعلم** على الوظيفة غير موثّق في ملف الباك. قرأته بنفس شكل مرفقات التسليم (D51). اسأل الباك للتأكيد.
4. **`MainActivity.kt` تغيّر** (قناة أندرويد صغيرة، وليس إعدادات build). يجب أن ينجح `flutter build apk` بعد أي تعديل عليه.
5. **لا commit:** كل التغييرات في شجرة العمل على فرع `takeover`، بانتظار مراجعتك.
