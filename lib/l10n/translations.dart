import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Singleton language manager — no Provider needed.
/// Listen to [notifier] to rebuild the whole app when language changes.
class AppLanguage {
  AppLanguage._();

  static final ValueNotifier<String> notifier = ValueNotifier<String>('en');

  static String get current => notifier.value;
  static bool get isRtl => current == 'ar';

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    notifier.value = prefs.getString('language') ?? 'en';
  }

  static Future<void> setLanguage(String code) async {
    notifier.value = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', code);
  }

  static String t(String key) =>
      _strings[current]?[key] ?? _strings['en']![key] ?? key;

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'app_title': 'A_SH APP chat',
      'login': 'Login',
      'signup': 'Sign Up',
      'create_account': 'Create an account',
      'have_account': 'I already have an account',
      'email': 'Email Address',
      'password': 'Password',
      'username': 'Username',
      'send_message': 'Write a message...',
      'no_messages': 'No messages yet. Say hello! 👋',
      'something_wrong': 'Something went wrong...',
      'online': 'Online',
      'last_seen': 'Last seen',
      'settings': 'Settings',
      'language': 'Language',
      'logout': 'Logout',
      'delete_for_me': 'Delete for me',
      'delete_for_everyone': 'Delete for everyone',
      'copy_text': 'Copy text',
      'reply': 'Reply',
      'cancel': 'Cancel',
      'replying_to': 'Replying to',
      'voice_message': '🎵 Voice Message',
      'photo': '📷 Photo',
      'camera': 'Camera',
      'gallery': 'Gallery',
      'select_image': 'Please select a profile image.',
      'deleted_message': 'This message was deleted',
      'hold_to_record': 'Hold to record voice',
      'voice_web_unsupported': 'Voice not available on Web',
      'recording': '🔴 Recording...',
      'english': 'English',
      'arabic': 'العربية',
      'invalid_email': 'Please enter a valid email address.',
      'short_password': 'Password must be at least 6 characters.',
      'short_username': 'Username must be at least 4 characters.',
      'auth_failed': 'Authentication failed.',
      'mic_permission': 'Microphone permission required.',
      'sending': 'Sending...',
      'emoji': 'Emoji',
      'choose_language': 'Choose Language',
      'copied': 'Copied to clipboard',
    },
    'ar': {
      'app_title': ' A_SH APP دردشة',
      'login': 'تسجيل الدخول',
      'signup': 'إنشاء حساب',
      'create_account': 'إنشاء حساب جديد',
      'have_account': 'لدي حساب بالفعل',
      'email': 'البريد الإلكتروني',
      'password': 'كلمة المرور',
      'username': 'اسم المستخدم',
      'send_message': 'اكتب رسالة...',
      'no_messages': 'لا توجد رسائل بعد. قل مرحباً! 👋',
      'something_wrong': 'حدث خطأ ما...',
      'online': 'متصل الآن',
      'last_seen': 'آخر ظهور',
      'settings': 'الإعدادات',
      'language': 'اللغة',
      'logout': 'تسجيل الخروج',
      'delete_for_me': 'حذف بالنسبة لي',
      'delete_for_everyone': 'حذف للجميع',
      'copy_text': 'نسخ النص',
      'reply': 'رد',
      'cancel': 'إلغاء',
      'replying_to': 'ردًا على',
      'voice_message': '🎵 رسالة صوتية',
      'photo': '📷 صورة',
      'camera': 'الكاميرا',
      'gallery': 'المعرض',
      'select_image': 'يرجى اختيار صورة للملف الشخصي.',
      'deleted_message': 'تم حذف هذه الرسالة',
      'hold_to_record': 'اضغط مطولاً للتسجيل',
      'voice_web_unsupported': 'التسجيل الصوتي غير متاح على الويب',
      'recording': '🔴 جاري التسجيل...',
      'english': 'English',
      'arabic': 'العربية',
      'invalid_email': 'يرجى إدخال بريد إلكتروني صحيح.',
      'short_password': 'كلمة المرور يجب أن تكون 6 أحرف على الأقل.',
      'short_username': 'اسم المستخدم يجب أن يكون 4 أحرف على الأقل.',
      'auth_failed': 'فشل التحقق.',
      'mic_permission': 'مطلوب إذن الميكروفون.',
      'sending': 'جاري الإرسال...',
      'emoji': 'إيموجي',
      'choose_language': 'اختر اللغة',
      'copied': 'تم النسخ',
    },
  };
}
