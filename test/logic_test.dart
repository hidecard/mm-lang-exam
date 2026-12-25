import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/logic.dart";
import "package:mm_lang_exam/src/models.dart";

Question q(
  String id,
  int answer, {
  String section = "reading",
  String topic = "t",
}) => Question(
  id: id,
  track: "korea",
  section: section,
  topic: topic,
  prompt: "p$id",
  options: const ["a", "b", "c", "d"],
  answerIndex: answer,
  explanationMm: "e",
);

void main() {
  group("content parsing", () {
    test("pack schema parses exactly", () {
      final pack = ContentPack.fromJson({
        "packId": "demo-korea",
        "track": "korea",
        "title": "Demo",
        "questions": [
          {
            "id": "k1",
            "track": "korea",
            "section": "listening",
            "topic": "work",
            "chapter": "ch02",
            "level": "EPS",
            "prompt": "p",
            "audioScript": "script",
            "options": ["a", "b", "c", "d"],
            "answerIndex": 2,
            "explanationMm": "mm",
            "lessonUrl": "https://www.atuthin.com/",
          },
        ],
        "vocab": [
          {
            "id": "v1",
            "track": "korea",
            "word": "공장",
            "reading": "gongjang",
            "meaningMm": "စက်ရုံ",
            "example": "e",
            "exampleMm": "em",
            "level": "EPS",
            "chapter": "ch02",
          },
        ],
        "mocks": [
          {
            "id": "m1",
            "track": "korea",
            "title": "Mock 1",
            "format": "EPS-TOPIK",
            "level": "EPS Basic",
            "durationMin": 50,
            "sections": [
              {
                "name": "Reading",
                "questionIds": ["k1"],
              },
            ],
          },
        ],
      });
      expect(pack.questions.single.isListening, isTrue);
      expect(pack.questions.single.answerIndex, 2);
      expect(pack.vocab.single.word, "공장");
      expect(pack.mocks.single.durationMin, 50);
      expect(pack.mocks.single.level, "EPS Basic");
      expect(pack.mocks.single.questionIds, ["k1"]);
    });

    test("writing prompt is not MCQ", () {
      final w = Question.fromJson({
        "id": "w1",
        "track": "english",
        "section": "writing",
        "prompt": "Write an essay",
        "options": <String>[],
        "answerIndex": -1,
        "explanationMm": "model",
      });
      expect(w.isWriting, isTrue);
      expect(w.isMcq, isFalse);
    });
  });

  group("mock scoring", () {
    test("counts correct, answered, sections and topics", () {
      final qs = [
        q("1", 0, topic: "a"),
        q("2", 1, topic: "a"),
        q("3", 2, section: "listening", topic: "b"),
        q("4", 3, section: "listening", topic: "b"),
      ];
      final r = scoreMock(qs, {"1": 0, "2": 0, "3": 2});
      expect(r.correct, 2);
      expect(r.total, 4);
      expect(r.answered, 3);
      expect(r.percent, 50);
      expect(r.bySection["reading"], [1, 2]);
      expect(r.byTopic["b"], [1, 2]);
    });

    test("empty mock scores zero", () {
      expect(scoreMock(const [], const {}).fraction, 0);
    });
  });

  group("SRS scheduling", () {
    final now = DateTime(2026, 12, 23);
    test("again resets to tomorrow", () {
      final s = srsReview(
        SrsState(intervalDays: 30, reps: 5, due: now),
        Grade.again,
        now: now,
      );
      expect(s.intervalDays, 1);
      expect(s.reps, 0);
      expect(s.due, DateTime(2026, 12, 24));
    });
    test("good grows 1 -> 3 -> interval*ease", () {
      var s = srsReview(SrsState(due: now), Grade.good, now: now);
      expect(s.intervalDays, 1);
      s = srsReview(s, Grade.good, now: now);
      expect(s.intervalDays, 3);
      s = srsReview(s, Grade.good, now: now);
      expect(s.intervalDays, (3 * 2.5).round());
    });
    test("easy starts at 3 days and raises ease", () {
      final s = srsReview(SrsState(due: now), Grade.easy, now: now);
      expect(s.intervalDays, 3);
      expect(s.ease, greaterThan(2.5));
    });
  });

  group("weak topics", () {
    test("weakest with enough data first", () {
      final stats = weakTopics([
        ["grammar", false],
        ["grammar", false],
        ["vocab", true],
        ["vocab", true],
        ["rare", false],
      ]);
      expect(stats.first.topic, "grammar");
      expect(stats.last.topic, "rare");
    });
  });

  group("gating and licence placeholder", () {
    test("first mock free, rest Pro", () {
      expect(canOpenMock(0, LicenceScope.none, "korea"), isTrue);
      expect(canOpenMock(1, LicenceScope.none, "korea"), isFalse);
      expect(canOpenMock(1, LicenceScope.korea, "korea"), isTrue);
      expect(canOpenMock(1, LicenceScope.japan, "korea"), isFalse);
      expect(canOpenMock(5, LicenceScope.bundle, "china"), isTrue);
    });
    test("practice/vocab free limits", () {
      // Free practice = first 10 per skill-section per level.
      final qs = [
        for (var i = 0; i < 15; i++)
          Question(
            id: "r$i",
            track: "japan",
            section: "Reading",
            level: "N5",
            prompt: "p",
            options: const ["a", "b"],
            answerIndex: 0,
          ),
        for (var i = 0; i < 15; i++)
          Question(
            id: "l$i",
            track: "japan",
            section: "Listening",
            level: "N5",
            prompt: "p",
            options: const ["a", "b"],
            answerIndex: 0,
          ),
        for (var i = 0; i < 3; i++)
          Question(
            id: "n4-$i",
            track: "japan",
            section: "Reading",
            level: "N4",
            prompt: "p",
            options: const ["a", "b"],
            answerIndex: 0,
          ),
      ];
      final free = freePracticeQuestions(qs, LicenceScope.none, "japan");
      expect(free.length, 10 + 10 + 3);
      expect(questionIsFreeSample(qs[9], qs), isTrue);
      expect(questionIsFreeSample(qs[10], qs), isFalse);
      expect(
        freePracticeQuestions(qs, LicenceScope.japan, "japan").length,
        qs.length,
      );
      expect(
        canUseVocabItem(kFreeVocabPerTrack - 1, LicenceScope.none, "china"),
        isTrue,
      );
    });
    test("old placeholder keys are invalid under Ed25519 verifier", () {
      final device = generateDeviceCode();
      expect(
        verifyLicenceKey("MLE1-BUNDLE-TEST-1234", deviceCode: device),
        LicenceScope.none,
      );
      expect(verifyLicenceKey("hello", deviceCode: device), LicenceScope.none);
    });
  });

  group("study plan helpers", () {
    test("daysUntil and dailyTarget", () {
      expect(daysUntil(DateTime(2027, 1, 2), DateTime(2026, 12, 23)), 10);
      expect(dailyTarget(95, 10), 10);
      expect(dailyTarget(0, 10), 0);
      expect(dailyTarget(5, 0), 5);
    });
    test("streak counts back from today/yesterday", () {
      final days = {"2026-12-22", "2026-12-23"};
      expect(currentStreak(days, DateTime(2026, 12, 23)), 2);
      expect(currentStreak(days, DateTime(2026, 12, 24)), 2);
      expect(currentStreak(days, DateTime(2026, 12, 26)), 0);
    });
    test("fmtClock", () {
      expect(fmtClock(65), "01:05");
      expect(fmtClock(3661), "1:01:01");
      expect(fmtClock(-5), "00:00");
    });
  });
}
