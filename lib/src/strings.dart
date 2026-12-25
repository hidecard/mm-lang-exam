/// UI strings. Burmese default, English toggle.
library;

class S {
  final bool mm;
  const S(this.mm);
  String t(String mmText, String enText) => mm ? mmText : enText;

  String get appName => "Mm Lang Exam";
  String get chooseTrack => t("ဘာသာ ရွေးပါ", "Choose a language track");
  String get offlineNote => t(
    "လုံးဝ Offline · Account မလို · ကြော်ငြာ မပါ",
    "Fully offline · No account · No ads",
  );
  String get mock => t("Mock စာမေးပွဲ", "Mock exams");
  String get practice =>
      t("အခန်းလိုက် လေ့ကျင့်ရန်", "Practice by topic / chapter");
  String get vocab => t("ဝေါဟာရ Flashcards", "Vocabulary flashcards");
  String get characters =>
      t("အက္ခရာ / Kanji လေ့ကျင့်ရန်", "Character / kanji practice");
  String get writing => t(
    "Writing (model + rubric self-check)",
    "Writing (model + rubric self-check)",
  );
  String get speaking =>
      t("Speaking (အသံသွင်း + self-check)", "Speaking (record + self-check)");
  String get wrongBook => t("မှားခဲ့သော မေးခွန်းများ", "Wrong-question book");
  String get weak => t("အားနည်းသော အကြောင်းအရာ", "Weak-topic analysis");
  String get plan => t("စာကျက်အစီအစဉ်", "Study plan");
  String get licence => t("Pro / Licence", "Pro / Licence");
  String get settings => t("Settings / Backup", "Settings / Backup");
  String get about => t("အကြောင်း / Disclaimer", "About / Disclaimer");
  String get questions => t("မေးခွန်း", "questions");
  String get minutes => t("မိနစ်", "min");
  String get free => t("အခမဲ့", "Free");
  String get pro => "Pro";
  String get lockedPro => t(
    "Pro ဖြင့်သာ ဖွင့်နိုင်ပါသည်။ Licence စာမျက်နှာတွင် ကြည့်ပါ။",
    "Pro only. See the Licence page.",
  );
  String get start => t("စတင်ရန်", "Start");
  String get submit => t("တင်သွင်းရန်", "Submit");
  String get next => t("နောက်တစ်ခု", "Next");
  String get previous => t("အရင်တစ်ခု", "Previous");
  String get flag => t("အလံထောင်", "Flag");
  String get result => t("ရလဒ် (ခန့်မှန်း)", "Result (estimate)");
  String get review => t("အဖြေ ပြန်ကြည့်ရန်", "Review answers");
  String get correct => t("မှန်သည်", "Correct");
  String get wrong => t("မှားသည်", "Wrong");
  String get explanation => t("မြန်မာ ရှင်းချက်", "Explanation (Myanmar)");
  String get lesson => t("AtuThin သင်ခန်းစာ", "AtuThin lesson");
  String get lessons => t("သင်ခန်းစာများ", "Lessons");
  String get lessonsDone => t("ပြီးသော သင်ခန်းစာ", "Lessons done");
  String get noLessons => t(
    "သင်ခန်းစာ မရှိသေးပါ — lesson pack ထည့်ပြီးမှ ပေါ်ပါမည်",
    "No lessons yet — they appear when a lesson pack is added",
  );
  String get objectives =>
      t("ဒီသင်ခန်းစာပြီးရင် ရမည့်အရာ", "What you will learn");
  String get stepByStep => t("အဆင့်ဆင့် သင်ယူရန်", "Learn step by step");
  String get examples => t("ဥပမာများ", "Examples");
  String get vocabTable => t("ဝေါဟာရ စာရင်း", "Vocabulary list");
  String get dialogue => t("စကားပြော လေ့ကျင့်ရန်", "Dialogue practice");
  String get checkpoint => t("Checkpoint စစ်ဆေးရန်", "Checkpoint quiz");
  String get checkpointHint => t(
    "အဖြေရွေးတိုင်း ချက်ချင်း စစ်ပေးမည်။ 70% မှန်လျှင် သင်ခန်းစာ ပြီးသည်ဟု မှတ်မည်။",
    "Instant feedback per answer. 70% correct marks the lesson complete.",
  );
  String get checkpointPassed => t(
    "Checkpoint အောင်ပြီး — သင်ခန်းစာ ပြီးပါပြီ",
    "Checkpoint passed — lesson complete",
  );
  String get checkpointRetry => t(
    "70% မပြည့်သေးပါ — ရှင်းချက်ဖတ်ပြီး ထပ်ကြိုးစားပါ",
    "Below 70% — read the explanations and try again",
  );
  String get retryCheckpoint => t("Checkpoint ထပ်လုပ်ရန်", "Retry checkpoint");
  String get markComplete => t("ပြီးပြီဟု မှတ်ရန်", "Mark lesson complete");
  String get completedUndo =>
      t("ပြီးပြီး (ပြန်ဖျက်ရန် နှိပ်ပါ)", "Completed (tap to undo)");
  String get relatedTopics => t("ဆက်စပ် အကြောင်းအရာ", "Related topics");
  String get openAtuthin => t("AtuThin သင်ခန်းစာ link", "AtuThin lesson link");
  String get linkCopied => t(
    "Link ကူးပြီး — app က offline မို့ browser မှာ paste လုပ်၍ ဖွင့်ပါ",
    "Link copied — this app is offline, paste it in your browser to open",
  );
  String get firstUnitFree => t(
    "အခမဲ့: အခြေခံ level ပထမ 30 သင်ခန်းစာ + skill တိုင်း ပထမ 20 ခု · Pro: သင်ခန်းစာအားလုံး",
    "Free: first 30 basic-level lessons + first 20 per skill · Pro: every lesson",
  );
  String get wordCol => t("စကားလုံး", "Word");
  String get readingCol => t("အသံထွက်", "Reading");
  String get meaningCol => t("အဓိပ္ပာယ်", "Meaning");
  String get reveal => t("အဖြေ ပြပါ", "Show answer");
  String get again => t("ထပ်လုပ်ရန်", "Again");
  String get good => t("ရသည်", "Good");
  String get easy => t("လွယ်သည်", "Easy");
  String get due => t("ဒီနေ့ ပြန်လုပ်ရန်", "Due today");
  String get noContent => t("Content မရှိသေးပါ", "No content yet");
  String get loading => t("ဖွင့်နေပါသည်…", "Loading…");
  String get audioComing => t(
    "အသံသည် ဖုန်း TTS voice ကို သုံးသည် — voice မရှိသေးလျှင် Settings > အသံ စစ်ဆေးရန် တွင် ကြည့်ပါ",
    "Audio uses your phone's TTS voice — if no voice is installed, see Settings > Voice check",
  );
  String get showScript => t("Script ပြပါ", "Show script");
  String get hideScript => t("Script ဖျောက်ပါ", "Hide script");

  // --- redesign additions -------------------------------------------------
  String get home => t("ပင်မ", "Home");
  String get practiceShort => t("လေ့ကျင့်ရန်", "Practice");
  String get mockShort => "Mock";
  String get lessonsShort => t("သင်ခန်းစာ", "Lessons");
  String get more => t("နောက်ထပ်", "More");
  String get continueLearning => t("ဆက်သင်ယူရန်", "Continue learning");
  String get streak => t("ဆက်တိုက် ကျက်ရက်", "Study streak");
  String get streakDays => t("ရက်", "days");
  String get startStreak => t("ဒီနေ့ စတင်လိုက်ပါ", "Start today");
  String get dailyGoal => t("ဒီနေ့ ရည်မှန်းချက်", "Daily goal");
  String get dailyGoalUnit => t("မေးခွန်း/ကတ်", "questions/cards");
  String get goalDone => t("ဒီနေ့ ရည်မှန်းချက် ပြည့်ပြီ", "Daily goal reached");
  String get allCaughtUp => t("အကုန် ပြီးပြီ", "All caught up");
  String get nextLesson => t("နောက်သင်ခန်းစာ", "Next lesson");
  String get allLessonsDone =>
      t("သင်ခန်းစာ အားလုံး ပြီးပြီ", "All lessons complete");
  String get check => t("စစ်ရန်", "Check");
  String get continueLabel => t("ဆက်လုပ်ရန်", "Continue");
  String get done => t("ပြီးပြီ", "Done");
  String get restart => t("အစက ပြန်လုပ်ရန်", "Restart");
  String get reviewMistakes => t("အမှားများ ပြန်လုပ်ရန်", "Review mistakes");
  String get sessionDone => t("ပြီးဆုံးပါပြီ", "Session complete");
  String get accuracy => t("မှန်နှုန်း", "Accuracy");
  String get timeUsed => t("ကြာချိန်", "Time");
  String get filters => t("စစ်ထုတ်ရန်", "Filters");
  String get all => t("အားလုံး", "All");
  String get topics => t("အကြောင်းအရာများ", "Topics");
  String get chapters => t("အခန်းများ", "Chapters");
  String get search => t("ရှာရန်", "Search");
  String get clearFilter => t("Filter ဖျက်ရန်", "Clear filter");
  String get flagged => t("အလံထောင်ထား", "Flagged");
  String get answered => t("ဖြေပြီး", "Answered");
  String get unanswered => t("မဖြေရသေး", "Unanswered");
  String get questionPalette => t("မေးခွန်း ရွေးရန်", "Question palette");
  String get briefing => t("စာမေးပွဲ မစခင်", "Before you start");
  String get startExam => t("စာမေးပွဲ စတင်ရန်", "Start exam");
  String get leaveExamTitle => t("စာမေးပွဲမှ ထွက်မလား?", "Leave this exam?");
  String get leaveExamBody => t(
    "ဖြေထားသော အဖြေများ ပျောက်သွားမည်။ ဆက်ဖြေရန် နေခဲ့ပါ။",
    "Your answers in this attempt will be discarded.",
  );
  String get stay => t("ဆက်ဖြေရန်", "Keep going");
  String get leave => t("ထွက်ရန်", "Leave");
  String get timeUp => t(
    "အချိန် ပြည့်ပြီ — အလိုအလျောက် တင်သွင်းပြီး",
    "Time up — submitted automatically",
  );
  String get retake => t("ထပ်ဖြေရန်", "Retake");
  String get back => t("ပြန်သွားရန်", "Back");
  String get best => t("အကောင်းဆုံး", "Best");
  String get attempts => t("ကြိုးစားမှု", "attempts");
  String get lastAttempt => t("နောက်ဆုံး", "Last");
  String get dueToday => t("ဒီနေ့ လုပ်ရန်", "Due today");
  String get wrongCount => t("မှားခဲ့သည်", "wrong");
  String get nextReview => t("နောက်ပြန်လုပ်ရန်", "Next review");
  String get notEnoughData =>
      t("အချက်အလက် မလုံလောက်သေး", "Not enough data yet");
  String get practiseThis => t("ဒီအကြောင်း လေ့ကျင့်ရန်", "Practise this topic");
  String get examDate => t("ဖြေရက်", "Exam date");
  String get pickDate => t("ရွေးရန်", "Pick");
  String get clearDate => t("ဖျက်ရန်", "Clear");
  String get daysLeft => t("ရက် ကျန်", "days left");
  String get examPassed => t("ဖြေရက် ကျော်သွားပြီ", "Exam date has passed");
  String get thisWeek => t("ဒီအပတ်", "This week");
  String get currentPlan => t("လက်ရှိ အစီအစဉ်", "Current plan");
  String get freePlan => t("အခမဲ့ (Free)", "Free");
  String get unlockStatus => t("ဘာသာလိုက် အခြေအနေ", "Unlock status by track");
  String get unlocked => t("ဖွင့်ပြီး", "Unlocked");
  String get paste => t("ကူးထည့်ရန်", "Paste");
  String get activate => t("ဖွင့်ရန်", "Activate");
  String get keyInvalid =>
      t("Key မမှန်ပါ — ပြန်စစ်ပါ", "Invalid key — please check it");
  String get proUnlocked => t("Pro ဖွင့်ပြီးပါပြီ", "Pro unlocked");
  String get oneDeviceOneKey => t(
    "Licence key တစ်ခုသည် device တစ်ခုအတွက်သာ ဖြစ်သည် (1 device, 1 key)။ App ကို ဖျက်ပြီး ပြန်ထည့်လျှင် Device code အသစ် ဖြစ်သွားပြီး key အသစ် ပြန်တောင်းရမည်။ Backup restore က progress ပဲ ပြန်ရမည်၊ licence မပါပါ။",
    "One licence key is for one device (1 device, 1 key). Reinstalling creates a new Device code, so ask the seller to re-issue your key. Backup restore brings progress back, not the licence.",
  );
  String get restoreConfirmTitle =>
      t("Restore လုပ်မလား?", "Restore this backup?");
  String get restoreConfirmBody => t(
    "လက်ရှိ progress အားလုံးကို backup ထဲက အချက်အလက်ဖြင့် အစားထိုးမည်။",
    "This replaces all current progress with the backup data.",
  );
  String get cancel => t("မလုပ်တော့", "Cancel");
  String get disclaimerShort => t(
    "ဤ app သည် official မဟုတ်ပါ — စာမေးပွဲပုံစံ လေ့ကျင့်ရန်သာ ဖြစ်သည်။",
    "This app is not official — it is a study aid in exam style only.",
  );
  String get audioUnavailable => t(
    "ဒီဘာသာအတွက် အသံ (voice) မရှိသေးပါ — Settings > အသံ စစ်ဆေးရန် တွင် voice download လုပ်နည်း ကြည့်ပါ",
    "No voice installed for this language yet — see Settings > Voice check for how to install one",
  );
  String get tapToReveal =>
      t("အဓိပ္ပာယ် ကြည့်ရန် နှိပ်ပါ", "Tap to reveal meaning");
  String get reviewedCards => t("ပြန်လုပ်ပြီး ကတ်", "Cards reviewed");
  String get chooseMeaning =>
      t("အဓိပ္ပာယ် မှန်တာ ရွေးပါ", "Choose the correct meaning");
  String get showReading => t("အသံထွက် ပြပါ", "Show reading");
  String get hideReading => t("အသံထွက် ဖျောက်ပါ", "Hide reading");
  String get finish => t("အဆုံးသတ်ရန်", "Finish");
  String get learnGroup => t("သင်ယူရန်", "Learn");
  String get testGroup => t("စစ်ဆေးရန်", "Test yourself");
  String get reviewGroup => t("ပြန်ကြည့်ရန်", "Review");
  String get planGroup => t("အစီအစဉ် / Pro", "Plan & Pro");

  String get disclaimer => t(
    "ဤ app သည် official မဟုတ်ပါ။ EPS-TOPIK / JLPT / JFT-Basic / IELTS / TOEIC / Duolingo English Test / HSK အမည်များကို စာမေးပွဲပုံစံ ဖော်ပြရန်သာ သုံးထားပြီး သက်ဆိုင်ရာ အဖွဲ့အစည်းများနှင့် ဆက်နွယ်မှု မရှိပါ။ Mock အမှတ်များသည် ခန့်မှန်းသာဖြစ်ပြီး အောင်ရန် အာမခံချက် မရှိပါ။ မေးခွန်းအားလုံး ကိုယ်တိုင်ရေးသားထားခြင်း ဖြစ်သည်။",
    "This app is not official. EPS-TOPIK / JLPT / JFT-Basic / IELTS / TOEIC / Duolingo English Test / HSK names are used only to describe exam styles (nominative use) and imply no affiliation. Mock scores are estimates with no pass guarantee. All questions are original, written for this app.",
  );
}
