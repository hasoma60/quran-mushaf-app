# flutter_local_notifications: يعتمد على Gson بأنواع عامة — R8 يجرد
# التواقيع فتنهار جدولة الإشعارات في نسخة release فقط.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
