import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_announcement.dart';
import '../screens/admin_announcements_screen.dart';
import '../screens/admin_announcement_editor_screen.dart';

class AdminAnnouncementsButton extends StatelessWidget {
  final String currentUserId;
  final String role;
  final bool isSuspended;

  const AdminAnnouncementsButton({
    super.key,
    required this.currentUserId,
    required this.role,
    this.isSuspended = false,
  });

  bool get _eligible =>
      !isSuspended &&
      ['admin', 'superAdmin'].contains(role) &&
      currentUserId.isNotEmpty &&
      FirebaseAuth.instance.currentUser?.uid == currentUserId;

  Future<void> _openEditor(
    BuildContext context, {
    AppAnnouncement? announcement,
  }) async {
    if (!_eligible || !context.mounted) return;

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminAnnouncementEditorScreen(
          currentUserId: currentUserId,
          role: role,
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
        builder: (screenContext) => AdminAnnouncementsScreen(
          currentUserId: currentUserId,
          role: role,
          isSuspended: isSuspended,
          onCreateAnnouncement: () => _openEditor(screenContext),
          onEditAnnouncement: (announcement) =>
              _openEditor(screenContext, announcement: announcement),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'System announcements',
      onPressed: _eligible ? () => _openAnnouncements(context) : null,
      icon: const Icon(
        Icons.campaign_outlined,
        color: Color(0xFFC6A15B),
        size: 25,
      ),
    );
  }
}
