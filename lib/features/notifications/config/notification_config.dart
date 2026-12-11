class NotificationConfig {
  NotificationConfig._();

  static const bool enabled = false;

  static const bool pushNotificationsEnabled = false;

  static const bool ownerAnnouncementsEnabled = false;

  static const bool systemAnnouncementsEnabled = false;

  static const String collection = 'notifications';

  static const int initialLimit = 50;

  static const int maximumLimit = 200;

  static const int maximumTitleLength = 150;

  static const int maximumBodyLength = 2000;
}
