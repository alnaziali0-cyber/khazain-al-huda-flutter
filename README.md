# خزائن الهدى — Flutter / Android

مستودع مشروع **خزائن الهدى**. يحتوي على تطبيق Flutter عربي باتجاه RTL، ومشروع Android أصلي، ومكتبة محتوى محلية، وخدمات API ولوحة إدارة.

## مكونات المستودع

- تطبيق Flutter: `apps/mobile/`، باستخدام Dart وRiverpod وGoRouter.
- مشروع Android: `apps/mobile/android/`، بمعرّف `org.khazainalhuda.khazain_al_huda`، مع Gradle Wrapper قابل للاستعادة والتحقق من البصمة عند أول تشغيل.
- مكتبة نصية محلية: `apps/mobile/assets/data/library/`، وتضم 103 مواد مفهرسة: 34 دراسة/فصلاً، و6 مقتطفات روايات/أحاديث، و12 مادة دعاء، و10 زيارات، و21 درساً أخلاقياً، و20 قصة تربوية خيالية.
- القرآن الكريم: بيانات محلية مع بيان مصدر وبصمات SHA-256 للتحقق البنيوي.
- الإشعارات: جدولة محلية لمواقيت الصلاة مع نافذة متجددة، وإعدادات Android لإعادة الجدولة بعد الإقلاع.
- الصوت: مشغل موحد باستخدام `audio_service` و`just_audio`، مع إعداد Android لخدمة الوسائط وأزرارها.
- خدمات الخادم ولوحة الإدارة: `services/api/` و`apps/admin/`.
- مكتبة الكتب: فهرس حديث شيعي مباشر من Thaqalayn، وبحث ببليوغرافي للكتب والروايات العربية عبر Open Library؛ لا تُنسخ النصوص أو ملفات PDF الخارجية دون إثبات الحقوق.
- سجل المصادر والحقوق: 40 مصدراً مرجعياً مع حالات استخدام وحدود إعادة التوزيع.
- تقارير المعمارية والتشغيل والمصادر والحقوق: `docs/`.

## تشغيل Android

المتطلبات: Flutter stable، Dart، Java 17، Android SDK، ومكونات Android SDK المطلوبة من Gradle.

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --debug
```

ينتج APK تجريبي محلياً في `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`. إعداد `release` الحالي يستخدم مفتاح debug مؤقتاً؛ لا تستخدمه للنشر. يجب إعداد مفتاح توقيع إنتاجي خارج Git وإدارة أسراره عبر CI.

## خدمات الخادم

الخادم مبني على FastAPI وقاعدة بيانات قابلة للتهيئة، ويقع في `services/api/`. راجع `services/api/.env.example` ووثائق `docs/OPERATIONS.md`. لا تضع أسراراً أو ملفات `.env` في Git.

## التحقق من المصدر

من جذر المستودع:

```bash
python3 scripts/audit_project.py
python3 -m compileall -q services/api content/resources/quran
node --check apps/admin/admin.js
pytest -q
```

ثم نفّذ `flutter analyze` و`flutter test` و`flutter build apk --debug` من `apps/mobile` في بيئة Flutter. راجع `docs/reports/DELIVERY_MANIFEST.md` و`docs/reports/ROUND30_BOOK_LIBRARY_RESEARCH_AND_UI_AR.md` و`docs/RELEASE_CHECKLIST.md` لمعرفة النطاق والقيود.

## الحدود المعروفة

- هذه لقطة مصدر Android؛ مجلد iOS غير مضمّن.
- كتالوج الصوتيات يحتوي فهارس وروابط خارجية، ولا يعني وجود تسجيلات قابلة لإعادة التوزيع. ملفات WAV المضمنة مؤثرات صغيرة للتسبيح فقط.
- القصص العشرون في المكتبة خيالية وتربوية وليست روايات تاريخية أو نصوصاً مأثورة.
- المقتطفات الدينية لا تعني تصحيح الأسانيد، وتظل المراجعة العلمية وحقوق كل مادة شرطاً للنشر النهائي.
- فهرس الكتب الخارجي لا يمنح حق إعادة نشر النصوص؛ تكامل Open Library يعرض metadata فقط، وتكامل Thaqalayn قراءة مباشرة دون حفظ محلي لنصوص الخدمة.
- لا يُعد نجاح فحوص المصدر اعتماداً دينياً أو تصريحاً بالإصدار التجاري.

## APK build

The Android release APK is built by `.github/workflows/android-apk.yml` when a `v*` tag is pushed. The resulting `Khazain-Al-Huda.apk` is attached to the GitHub Release.
