import 'package:cloud_firestore/cloud_firestore.dart';

class Note {
  const Note(
    this.id,
    this.title,
    this.content,
    this.subject,
    this.createdAt,
    this.updatedAt, [
    this.images = const [],
    this.audio,
    this.location,
    this.richText,
  ]);

  final List<String> images;
  final String? audio;
  final String? richText;
  final GeoPoint? location;

  final String id, title, content, subject;
  final DateTime? createdAt, updatedAt;

  factory Note.fromFirestore(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    return Note.fromMap(doc.id, doc.data());
  }

  factory Note.fromMap(String id, Map<String, dynamic> data) {
    return Note(
      id,
      data['title'] as String,
      data['content'] as String,
      data['subject'] as String,
      (data['createdAt'] as Timestamp?)?.toDate(),
      (data['updatedAt'] as Timestamp?)?.toDate(),
      List<String>.from(data['images'] as List? ?? const []),
      data['audio'] as String?,
      data['location'] as GeoPoint?,
      data['richText'] as String?,
    );
  }

  static Map<String, Object> toFirestore({
    required String title,
    required String content,
    required String subject,
    required bool creating,
  }) => {
    'title': title,
    'content': content,
    'subject': subject,
    if (creating) 'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
