import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/logic.dart";
import "package:mm_lang_exam/src/store.dart";

/// v0.3.0 Pro expansion: real bundled content counts, 4 skills per track,
/// and Pro gating (free core unchanged, appended content is Pro).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;
  setUpAll(() async {
    state = AppState();
    await state.load();
  });

  test("bundled totals: 363 lessons, 5080 questions, 8362 vocab, 75 mocks",
      () {
    var lessons = 0, questions = 0, vocab = 0, mocks = 0;
    for (final track in const ["korea", "japan", "english", "china"]) {
      lessons += state.lessonsFor(track).length;
      questions += state.questionsFor(track).length;
      vocab += state.vocabFor(track).length;
      mocks += state.mocksFor(track).length;
    }
    expect(lessons, 363);
    expect(questions, 5080);
    expect(vocab, 8362);
    expect(mocks, 75);
    expect(state.lessonsFor("korea").length, 90);
    expect(state.lessonsFor("japan").length, 95);
    expect(state.lessonsFor("english").length, 100);
    expect(state.lessonsFor("china").length, 78);
  });

  test("every track has all 4 skills with speaking/writing prompts", () {
    for (final track in const ["korea", "japan", "english", "china"]) {
      for (final stat in skillStats(state.questionsFor(track), const {})) {
        expect(stat.total, greaterThan(0),
            reason: "$track ${stat.skill} must not be empty");
      }
      final speaking = state
          .questionsFor(track)
          .where((q) => q.isSpeaking && !q.isMcq)
          .length;
      final writing = state
          .questionsFor(track)
          .where((q) => q.isWriting && !q.isMcq)
          .length;
      expect(speaking, greaterThanOrEqualTo(20), reason: track);
      expect(writing, greaterThanOrEqualTo(20), reason: track);
    }
  });

  test("free core unchanged; appended Pro lessons/mocks stay locked", () {
    for (final track in const ["korea", "japan", "english", "china"]) {
      final lessons = state.lessonsFor(track);
      // First unit free, later units Pro without a licence.
      expect(lessonIsFree(lessons.first, lessons), isTrue, reason: track);
      // Free lesson counts are exactly the pre-expansion v0.2.0 counts.
      const freeCounts = {"korea": 5, "japan": 6, "english": 24, "china": 2};
      expect(lessons.where((l) => lessonIsFree(l, lessons)).length,
          freeCounts[track],
          reason: "$track free core must not shrink or grow");
      expect(canOpenLesson(lessons.last, lessons, LicenceScope.none),
          isFalse,
          reason: "$track last (Pro expansion) lesson must be locked");
      expect(
          canOpenLesson(lessons.last, lessons, LicenceScope.bundle), isTrue);
      // First mock free, appended mocks Pro.
      expect(mockIsFree(0), isTrue);
      expect(canOpenMock(state.mocksFor(track).length - 1,
          LicenceScope.none, track), isFalse,
          reason: "$track last mock must be Pro");
      // Practice/vocab free sample sizes unchanged.
      expect(canUsePracticeItem(kFreePracticePerTrack - 1,
          LicenceScope.none, track), isTrue);
      expect(canUsePracticeItem(kFreePracticePerTrack, LicenceScope.none,
          track), isFalse);
      expect(canUseVocabItem(kFreeVocabPerTrack, LicenceScope.none, track),
          isFalse);
    }
  });

  test("every lesson checkpoint has 5 valid questions", () {
    for (final track in const ["korea", "japan", "english", "china"]) {
      for (final lesson in state.lessonsFor(track)) {
        expect(lesson.checkpoint.length, 5, reason: lesson.id);
        for (final cp in lesson.checkpoint) {
          expect(cp.isValid, isTrue, reason: lesson.id);
        }
      }
    }
  });
}
