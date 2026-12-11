import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_announcement.dart';
import '../screens/owner_announcements_screen.dart';
import '../screens/owner_announcement_editor_screen.dart';

class OwnerAnnouncementsButton extends StatelessWidget {
  final String currentUserId;
  final bool isVerified;
  final bool isSuspended;

  const OwnerAnnouncementsButton({
    super.key,
    required this.currentUserId,
    required this.isVerified,
    this.isSuspended = false,
  });

  bool get _eligible =>
      isVerified &&
      !isSuspended &&
      currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == currentUserId;

  Future<void> _openEditor(
    BuildContext context, {
    AppAnnouncement? announcement,
  }) async {
    if (!_eligible || !context.mounted) return;

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OwnerAnnouncementEditorScreen(
          currentUserId: currentUserId,
          isVerified: isVerified,
          isSuspended: isSuspended,
          announcement: announcement,
        ),
      ),
    );
  }

  Future<void> _openAnnouncements(BuildContext context) async {
    if (!_eligible) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (screenContext) {
          return OwnerAnnouncementsScreen(
            currentUserId: currentUserId,
            isVerified: isVerified,
            isSuspended: isSuspended,
            onCreateAnnouncement: () => _openEditor(screenContext),
            onEditAnnouncement: (announcement) =>
                _openEditor(screenContext, announcement: announcement),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Tenant announcements',
      onPressed: _eligible ? () => _openAnnouncements(context) : null,
      icon: const Icon(
        Icons.campaign_outlined,
        color: Color(0xFFC6A15B),
        size: 25,
      ),
    );
  }
}
