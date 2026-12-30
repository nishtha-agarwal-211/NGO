/// App-wide constants.
class AppConstants {
  AppConstants._();

  // App Info
  static const String appName = 'Shree Shyam Seva Samiti';
  static const String appNameHindi = 'श्री श्याम सेवा समिति';
  static const String tagline = 'नर सेवा, नारायण सेवा';
  static const String appVersion = '1.0.0';

  // Reminder Settings
  static const int birthdayReminderDays = 7;
  static const int eventReminderHours = 24;

  // Pagination
  static const int defaultPageSize = 20;

  // Image Settings (applied client-side before every upload)
  //
  // Images are downscaled to fit inside a 1600x1600 box (~1600 px longest side
  // per PRD v2.0 F04) and re-encoded as JPEG at [imageQuality]; the compressor
  // then walks quality down until the file fits within [imageTargetMaxBytes].
  static const int imageMaxWidth = 1600;
  static const int imageMaxHeight = 1600;
  static const int imageQuality = 78;
  static const int imageTargetMaxBytes = 400 * 1024;
  static const int imageRawMaxBytes = 25 * 1024 * 1024; // Reject corrupt/huge raw files (>25 MB)

  // Thumbnails stored alongside full-size images
  static const int thumbnailWidth = 300;
  static const int thumbnailHeight = 300;
  static const int thumbnailQuality = 70;

  // Member avatars (square, small, cheap to serve)
  static const int avatarMaxSize = 512;
  static const int avatarQuality = 80;
  static const int avatarTargetMaxBytes = 150 * 1024;

  // Decode sizes in physical pixels for image widgets. Decoding at display
  // size instead of full resolution keeps scrolling smooth on low-RAM phones.
  static const int listThumbnailCachePx = 300;   // 70-90px list thumbnails
  static const int gridThumbnailCachePx = 400;   // 3-column gallery tiles
  static const int avatarCachePx = 256;          // list / form / profile avatars
  static const int detailImageCachePx = 1080;    // detail headers and banners

  // Video Settings
  static const int videoMaxDurationSeconds = 60; // 1 minute max
  static const int videoMaxSizeMB = 25;          // 25 MB max
  static const int videoMaxBytes = videoMaxSizeMB * 1024 * 1024;

  // Offline Sync
  static const Duration syncInterval = Duration(minutes: 5);
  static const int maxRetryAttempts = 3;

  // PRD v2.0 Supabase Table Names (singular)
  static const String profileTable = 'profile';
  static const String memberTable = 'member';
  static const String donorTable = 'donor';
  static const String donationTable = 'donation';
  static const String projectTable = 'project';
  static const String eventTable = 'event';
  static const String eventSheetTable = 'event_sheet';
  static const String eventVolunteerTable = 'event_volunteer';
  static const String expenseTable = 'expense';
  static const String mediaTable = 'media';
  static const String newsItemTable = 'news_item';

  // Legacy Table Names (to be removed as Steps 3–6 migrate each feature)
  static const String profilesTable = 'profiles';
  static const String membersTable = 'members';
  static const String donorsTable = 'donors';
  static const String donationsTable = 'donations';
  static const String projectsTable = 'projects';
  static const String eventsTable = 'events';
  static const String eventVolunteersTable = 'event_volunteers';
  static const String eventExpensesTable = 'event_expenses';
  static const String photosTable = 'photos';
  static const String newsItemsTable = 'news_items';

  // Day of Week (matching PostgreSQL convention used in schema)
  static const Map<int, String> dayOfWeekNames = {
    0: 'Sunday',
    1: 'Monday',
    2: 'Tuesday',
    3: 'Wednesday',
    4: 'Thursday',
    5: 'Friday',
    6: 'Saturday',
  };
}
