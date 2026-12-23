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
      "Fully offline · No account · No ads");
  String get mock => t("Mock စာမေးပွဲ", "Mock exams");
  String get practice => t("အခန်းလိုက် လေ့ကျင့်ရန်", "Practice by topic / chapter");
  String get vocab => t("ဝေါဟာရ Flashcards", "Vocabulary flashcards");
  String get characters => t("အက္ခရာ / Kanji လေ့ကျင့်ရန်", "Character / kanji practice");
  String get writing => t("Writing (model + rubric self-check)",
      "Writing (model + rubric self-check)");
  String get speaking => t("Speaking (prompt + self-check)", "Speaking (prompt + self-check)");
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
      "Pro only. See the Licence page.");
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
      "No lessons yet — they appear when a lesson pack is added");
  String get objectives => t("ဒီသင်ခန်းစာပြီးရင် ရမည့်အရာ", "What you will learn");
  String get stepByStep => t("အဆင့်ဆင့် သင်ယူရန်", "Learn step by step");
  String get examples => t("ဥပမာများ", "Examples");
  String get vocabTable => t("ဝေါဟာရ စာရင်း", "Vocabulary list");
  String get dialogue => t("စကားပြော လေ့ကျင့်ရန်", "Dialogue practice");
  String get checkpoint => t("Checkpoint စစ်ဆေးရန်", "Checkpoint quiz");
  String get checkpointHint => t(
      "အဖြေရွေးတိုင်း ချက်ချင်း စစ်ပေးမည်။ 70% မှန်လျှင် သင်ခန်းစာ ပြီးသည်ဟု မှတ်မည်။",
      "Instant feedback per answer. 70% correct marks the lesson complete.");
  String get checkpointPassed =>
      t("Checkpoint အောင်ပြီး — သင်ခန်းစာ ပြီးပါပြီ", "Checkpoint passed — lesson complete");
  String get checkpointRetry => t(
      "70% မပြည့်သေးပါ — ရှင်းချက်ဖတ်ပြီး ထပ်ကြိုးစားပါ",
      "Below 70% — read the explanations and try again");
  String get retryCheckpoint => t("Checkpoint ထပ်လုပ်ရန်", "Retry checkpoint");
  String get markComplete => t("ပြီးပြီဟု မှတ်ရန်", "Mark lesson complete");
  String get completedUndo =>
      t("ပြီးပြီး (ပြန်ဖျက်ရန် နှိပ်ပါ)", "Completed (tap to undo)");
  String get relatedTopics => t("ဆက်စပ် အကြောင်းအရာ", "Related topics");
  String get openAtuthin => t("AtuThin သင်ခန်းစာ link", "AtuThin lesson link");
  String get linkCopied => t(
      "Link ကူးပြီး — app က offline မို့ browser မှာ paste လုပ်၍ ဖွင့်ပါ",
      "Link copied — this app is offline, paste it in your browser to open");
  String get firstUnitFree => t(
      "အခမဲ့: ပထမ unit သင်ခန်းစာအားလုံး · Pro: သင်ခန်းစာအားလုံး",
      "Free: all lessons in the first unit · Pro: every lesson");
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
      "အသံဖိုင် မပါသေးပါ — script ကို ဖတ်၍ လေ့ကျင့်ပါ (listening အစစ်မဟုတ်သေးပါ)",
      "Audio not included yet — read the script to practise (not real listening yet)");
  String get showScript => t("Script ပြပါ", "Show script");
  String get hideScript => t("Script ဖျောက်ပါ", "Hide script");
  String get disclaimer => t(
      "ဤ app သည် official မဟုတ်ပါ။ EPS-TOPIK / JLPT / JFT-Basic / IELTS / TOEIC / Duolingo English Test / HSK အမည်များကို စာမေးပွဲပုံစံ ဖော်ပြရန်သာ သုံးထားပြီး သက်ဆိုင်ရာ အဖွဲ့အစည်းများနှင့် ဆက်နွယ်မှု မရှိပါ။ Mock အမှတ်များသည် ခန့်မှန်းသာဖြစ်ပြီး အောင်ရန် အာမခံချက် မရှိပါ။ မေးခွန်းအားလုံး ကိုယ်တိုင်ရေးသားထားခြင်း ဖြစ်သည်။",
      "This app is not official. EPS-TOPIK / JLPT / JFT-Basic / IELTS / TOEIC / Duolingo English Test / HSK names are used only to describe exam styles (nominative use) and imply no affiliation. Mock scores are estimates with no pass guarantee. All questions are original, written for this app.");
}
