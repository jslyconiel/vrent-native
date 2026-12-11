import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'message_owner_button.dart';

class PropertyMessageSection extends StatelessWidget {
  final String propertyId;
  final String propertyTitle;
  final String ownerId;
  final String ownerName;
  final String city;
  final bool isPublished;
  final bool isRestricted;
  final bool ownerVerified;
  final bool messagingEnabled;

  const PropertyMessageSection({
    super.key,
    required this.propertyId,
    required this.propertyTitle,
    required this.ownerId,
    required this.ownerName,
    required this.city,
    required this.isPublished,
    required this.isRestricted,
    required this.ownerVerified,
    this.messagingEnabled = false,
  });

  static const _gold = Color(0xFFC6A15B);
  static const _sage = Color(0xFFA9BFB1);

  bool get _propertyEligible =>
      propertyId.isNotEmpty &&
      ownerId.isNotEmpty &&
      isPublished &&
      !isRestricted &&
      ownerVerified &&
      city == 'Oroquieta City';

  @override
  Widget build(BuildContext context) {
    if (!_propertyEligible) {
      return const SizedBox.shrink();
    }

    if (!messagingEnabled) {
      return const SizedBox(
        width: double.infinity,
        height: 54,
        child: OutlinedButton(
          onPressed: null,
          child: Text('Messaging coming soon'),
        ),
      );
    }

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;

        if (authSnapshot.hasError || user == null || user.uid == ownerId) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          key: ValueKey(user.uid),
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Messaging is currently unavailable.',
                style: TextStyle(color: _sage, fontSize: 12),
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(color: _gold),
                ),
              );
            }

            final data = snapshot.data?.data();

            if (data == null ||
                data['role'] != 'renter' ||
                data['isSuspended'] != false ||
                FirebaseAuth.instance.currentUser?.uid != user.uid) {
              return const SizedBox.shrink();
            }

            final name = data['fullName'];

            if (name is! String || name.trim().isEmpty) {
              return const SizedBox.shrink();
            }

            return MessageOwnerButton(
              key: ValueKey('${propertyId}_${user.uid}'),
              propertyId: propertyId,
              propertyTitle: propertyTitle,
              ownerId: ownerId,
              ownerName: ownerName,
              renterId: user.uid,
              renterName: name,
              city: city,
              isPublished: isPublished,
              isRestricted: isRestricted,
              ownerVerified: ownerVerified,
              messagingEnabled: messagingEnabled,
            );
          },
        );
      },
    );
  }
}
