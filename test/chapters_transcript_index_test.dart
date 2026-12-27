import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/ui/player/chapters_transcript_panel.dart';

void main() {
  test('indexTranscriptChapters handles boundaries, empty chapters, and trailing cues', () {
    const chapters = [
      PodcastChapter(title: 'Intro', startTime: Duration.zero),
      PodcastChapter(title: 'Empty Gap', startTime: Duration(seconds: 30)),
      PodcastChapter(title: 'Main', startTime: Duration(seconds: 30)),
      PodcastChapter(title: 'Outro', startTime: Duration(seconds: 120)),
    ];
    const cues = [
      TranscriptCue(startTime: Duration.zero, text: 'At start'),
      TranscriptCue(startTime: Duration(seconds: 29), text: 'End of intro'),
      TranscriptCue(startTime: Duration(seconds: 30), text: 'Exact boundary'),
      TranscriptCue(startTime: Duration(seconds: 119), text: 'End of main'),
      TranscriptCue(startTime: Duration(seconds: 120), text: 'Start of outro'),
      TranscriptCue(startTime: Duration(seconds: 180), text: 'Tail cue'),
    ];

    final ranges = indexTranscriptChapters(chapters, cues);
    expect(ranges, [
      (startIndex: 0, endIndex: 2),
      (startIndex: 2, endIndex: 2),
      (startIndex: 2, endIndex: 4),
      (startIndex: 4, endIndex: 6),
    ]);
  });

  test('indexTranscriptChapters handles empty chapters and empty cues', () {
    expect(indexTranscriptChapters(const [], const []), isEmpty);
    const chapters = [PodcastChapter(title: 'Only', startTime: Duration.zero)];
    expect(indexTranscriptChapters(chapters, const []), [
      (startIndex: 0, endIndex: 0),
    ]);
  });
}
