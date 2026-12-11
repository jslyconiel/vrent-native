class MessagingConfig {
  MessagingConfig._();

  // Keep false until security validation is complete.
  static const bool enabled = false;

  static const bool textMessagesEnabled = true;

  static const bool attachmentsEnabled = false;

  static const bool readReceiptsEnabled = true;

  static const int maximumMessageLength = 2000;

  static const int initialMessageLimit = 50;

  static const int maximumMessageLimit = 200;

  static const int maximumUnreadCount = 1000000;

  static const String supportedCity = 'Oroquieta City';
}
