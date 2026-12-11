class MediaActionResult {
  final String propertyId;
  final String mediaId;
  final String? caption;
  final bool? isCover;
  final String? status;
  final String? taskId;
  final String? replacementCoverId;
  final bool alreadyRequested;

  const MediaActionResult({
    required this.propertyId,
    required this.mediaId,
    this.caption,
    this.isCover,
    this.status,
    this.taskId,
    this.replacementCoverId,
    this.alreadyRequested = false,
  });

  bool get isDeleting => status == 'deleting';

  bool get isDeleted => status == 'deleted';

  bool get deletionAccepted => isDeleting || isDeleted;

  factory MediaActionResult.fromMap(Map<String, dynamic> map) {
    return MediaActionResult(
      propertyId: map['propertyId'] as String,

      mediaId: map['mediaId'] as String,

      caption: map['caption'] as String?,

      isCover: map['isCover'] as bool?,

      status: map['status'] as String?,

      taskId: map['taskId'] as String?,

      replacementCoverId: map['replacementCoverId'] as String?,

      alreadyRequested: map['alreadyRequested'] == true,
    );
  }
}
