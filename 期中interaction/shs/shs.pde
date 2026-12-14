// ==========================================
// 如果"haha.ino"的程式碼已成功傳輸至開發版上，再來操作這個檔案
// 執行前，請下載Sound Library後先執行，並依下方視窗Available Serial Ports:中選擇對應的序列埠
// 並更改第30行程式碼中的數字"int serialPortIndex = 0"(序列埠由上到下對應數字0、1、2、3...);
// 成功後，下方視窗會出現Arduino connected.即可遊玩(如未成功，請參考期中作品說明.pdf第八點，第五步之後)
// ==========================================
import processing.sound.*;
import processing.serial.*;
import java.util.ArrayList;
import java.util.Comparator;

// ==========================================
// JOYSTICK RHYTHM MASTER
// ==========================================

// 畫面設定
final int SCREEN_W = 600;
final int SCREEN_H = 680;

// 遊戲狀態
final int MENU = 0;
final int PLAYING = 1;
final int RESULT = 2;
final int LEADERBOARD = 3;

int gameState = MENU;

// ==========================================
// 排行榜設定（依歌曲與難度分開）
// ==========================================

ArrayList<ScoreRecord> leaderboard =
  new ArrayList<ScoreRecord>();

final int MAX_RECORDS_PER_CATEGORY = 10;

String leaderboardPath;

int leaderboardSongIndex = 0;
int leaderboardDifficulty = 0;

boolean scoreSaved = false;

// ==========================================
// Arduino Serial 設定
// ==========================================
Serial port;
int serialPortIndex = 2;

// ==========================================
// 音樂設定
// ==========================================

SoundFile[] songs;

String[] songNames = {
  "Sport Electro",
  "Cookie Run Music",
  "HYPERPOP type Beat"
};

String[] songFiles = {
  "song1.mp3",
  "song2.mp3",
  "song3.mp3"
};

// 三首歌曲統一 BPM
int[] songBPM = {
  120, 120, 120
};

// 0 = LEFT
// 1 = DOWN
// 2 = UP
// 3 = RIGHT

int[][] songPatterns = {
  {
    2,0,1,3,2,3,0,1,
    1,2,3,0,3,1,2,0
  },

  {
    0,1,2,3,0,2,1,3,
    3,2,1,0,1,3,0,2,
    2,0,3,1
  },

  {
    2,3,1,0,3,0,2,1,
    0,2,3,1,1,0,3,2,
    2,1,0,3,3,1,2,0
  }
};

int songIndex = 0;

// 歌曲起始偏移
int[] songOffsetMs = {
  0, 0, 0
};

// 遊戲時間：60 秒
int gameDurationMs = 60000;

int musicStartTime = 0;

boolean musicStarted = false;

// ==========================================
// 初始反應時間設定
// ==========================================

int initialReactionTimeMs = 500;

// ==========================================
// 難度設定
// ==========================================

// 0 = Easy
// 1 = Normal
// 2 = Hard

String[] difficultyNames = {
  "EASY",
  "NORMAL",
  "HARD"
};

int difficulty = 0;

// 箭頭下落時間
int[] approachTimes = {
  1800, 1500, 1200
};

// 判定時間
int[] perfectWindows = {
  130, 100, 70
};

int[] goodWindows = {
  230, 200, 150
};

int[] badWindows = {
  330, 300, 250
};

// ==========================================
// 箭頭與遊戲畫面
// ==========================================

ArrayList<Note> notes = new ArrayList<Note>();

// 長按音符設定：每 300 毫秒判定一次，持續 1200 毫秒
final int HOLD_TICK_MS = 300;
final int HOLD_DURATION_MS = 1200;
final int HOLD_NOTE_INTERVAL = 8;

Note activeHoldNote = null;
int activeHoldRating = -1;
int nextHoldTickTime = 0;
int holdEndTime = 0;
int heldLane = -1;
boolean[] keyDown = new boolean[4];

float laneTop = 160;
float judgmentY = 540;

float[] laneX = {
  150, 250, 350, 450
};

String[] laneNames = {
  "LEFT", "DOWN", "UP", "RIGHT"
};

color[] laneColors = {
  color(80, 150, 255),
  color(80, 220, 150),
  color(255, 190, 70),
  color(220, 100, 255)
};

// ==========================================
// 分數與 Combo
// ==========================================

int score = 0;

int combo = 0;
int maxCombo = 0;

int perfectCount = 0;
int goodCount = 0;
int badCount = 0;
int missCount = 0;

// ==========================================
// 判定文字
// ==========================================

ArrayList<JudgmentText> judgmentTexts =
  new ArrayList<JudgmentText>();

ArrayList<BonusText> bonusTexts =
  new ArrayList<BonusText>();

// ==========================================
// Processing setup
// ==========================================

void setup() {

  size(600, 680);

  surface.setTitle("Music Game");

  textAlign(CENTER, CENTER);

  // 排行榜檔案固定存放在 Processing 專案資料夾
  leaderboardPath = sketchPath("leaderboard.txt");
  println("Leaderboard file location:");
  println(leaderboardPath);
  loadLeaderboard();

  // 載入歌曲
  songs = new SoundFile[3];

  for (int i = 0; i < songs.length; i++) {
    songs[i] = new SoundFile(this, songFiles[i]);
  }

  // 連接 Arduino
  println("Available Serial Ports:");

  println(Serial.list());

  try {

    if (Serial.list().length > 0) {

      port = new Serial(
        this,
        Serial.list()[serialPortIndex],
        9600
      );

      port.clear();

      println("Arduino connected.");

    } else {

      println("No Serial Port Found.");

    }

  } catch(Exception e) {

    println("Serial connection failed.");
    println(e);

  }
}

// ==========================================
// 主畫面
// ==========================================

void draw() {

  background(20, 24, 40);

  if (gameState == MENU) {

    drawMenu();

  } else if (gameState == PLAYING) {

    drawGame();

  } else if (gameState == RESULT) {

    drawResult();

  } else if (gameState == LEADERBOARD) {

    drawLeaderboard();

  }
}

// ==========================================
// 選單畫面
// ==========================================

void drawMenu() {

  fill(255);
  textSize(34);

  text(
    "MUSIC GAME",
    width / 2,
    100
  );

  // 歌曲選擇
  textSize(22);
  fill(255, 210, 80);

  text("SELECT SONG", width / 2, 210);

  fill(255);
  textSize(20);

  text(
    songNames[songIndex],
    width / 2,
    255
  );

  textSize(15);
  fill(160, 180, 220);

  text(
    "LEFT / RIGHT : CHANGE SONG",
    width / 2,
    295
  );

  // 難度選擇
  fill(255, 210, 80);
  textSize(22);

  text(
    "SELECT DIFFICULTY",
    width / 2,
    370
  );

  fill(255);
  textSize(24);

  text(
    difficultyNames[difficulty],
    width / 2,
    415
  );

  textSize(15);
  fill(160, 180, 220);

  text(
    "UP / DOWN : CHANGE DIFFICULTY",
    width / 2,
    455
  );

  // 操作說明
  fill(255);
  textSize(19);

  text(
    "PRESS JOYSTICK OR 'ENTER' TO START",
    width / 2,
    550
  );

  textSize(14);
  fill(150, 170, 200);

  text(
    "USE JOYSTICK OR ARROW KEYS TO PLAY",
    width / 2,
    590
  );

  text(
    "GAME TIME : 60 SECONDS",
    width / 2,
    620
  );

  text(
    "PRESS 'L' TO VIEW LEADERBOARD",
    width / 2,
    650
  );
}

// ==========================================
// 開始遊戲
// ==========================================

void startGame() {

  scoreSaved = false;

  score = 0;

  combo = 0;
  maxCombo = 0;

  perfectCount = 0;
  goodCount = 0;
  badCount = 0;
  missCount = 0;

  judgmentTexts.clear();
  bonusTexts.clear();

  notes.clear();

  activeHoldNote = null;
  activeHoldRating = -1;
  heldLane = -1;
  for (int i = 0; i < keyDown.length; i++) {
    keyDown[i] = false;
  }

  // 產生箭頭
  generateNotes();

  // 立即開始音樂
  musicStartTime = millis();

  musicStarted = true;

  gameState = PLAYING;

  songs[songIndex].play();

  sendArduino("LED_ON");
}

// ==========================================
// 產生箭頭
// ==========================================

void generateNotes() {

  notes.clear();

  // 三首歌 BPM 相同，均為 120
  float beatTime = 60000.0 / songBPM[songIndex];

  float stepTime = 0;

  // 箭頭間隔只由難度決定（保留原本設定）
  if (difficulty == 0) {

    // 簡單：每 2 拍一次
    stepTime = beatTime * 2;

  } else if (difficulty == 1) {

    // 中等：每 1 拍一次
    stepTime = beatTime;

  } else {

    // 困難：每 0.75 拍一次
    stepTime = beatTime * 0.75;

  }

  int patternLength = songPatterns[songIndex].length;
  int patternIndex = 0;
  int generatedNoteCount = 0;
  float nextAllowedTime = 0;

  // 第一個箭頭的目標時間
  float firstTargetTime =
    initialReactionTimeMs +
    approachTimes[difficulty];

  // 只產生前 60 秒的箭頭
  for (
    float target = firstTargetTime;
    target < gameDurationMs;
    target += stepTime
  ) {

    int lane = songPatterns[songIndex][patternIndex];
    patternIndex++;
    if (patternIndex >= patternLength) {
      patternIndex = 0;
    }

    // 長按期間及結束判定前，暫停產生下一個箭頭，避免操作衝突
    if (target < nextAllowedTime) {
      continue;
    }

    // 每 8 個實際產生的箭頭安排 1 個長按箭頭
    boolean isHold =
      (generatedNoteCount % HOLD_NOTE_INTERVAL == HOLD_NOTE_INTERVAL - 1);

    notes.add(new Note(lane, target, isHold));
    generatedNoteCount++;

    if (isHold) {
      nextAllowedTime =
        target + HOLD_DURATION_MS + badWindows[difficulty] + stepTime;
    }
  }
}

// ==========================================
// 遊戲主畫面
// ==========================================

void drawGame() {

  background(20, 24, 40);

  int songElapsed =
    millis() - musicStartTime;

  updateHold(songElapsed);

  drawInformation(songElapsed);

  drawLanes();

  drawNotes(songElapsed);

  checkMiss(songElapsed);

  drawJudgmentTexts();

  drawBonusTexts();

  // 判斷是否所有箭頭都已經結算
  boolean allJudged = true;

  for (Note n : notes) {

    if (!n.judged) {

      allJudged = false;
      break;

    }
  }

  // 60 秒結束，而且所有箭頭都已判定
  if (
    songElapsed >= gameDurationMs &&
    allJudged
  ) {

    endGame();

  }
}

// ==========================================
// 顯示分數、時間與 Combo
// ==========================================

void drawInformation(int songElapsed) {

  fill(255);

  textAlign(LEFT, CENTER);
  textSize(18);

  text(
    "SCORE : " + score,
    20,
    35
  );

  text(
    "COMBO : " + combo,
    20,
    65
  );

  // Combo 每 5 次增加 10 分
  int comboBonus = 0;

  if (combo > 0) {

    comboBonus =
      ((combo - 1) / 5) * 10;

  }

  text(
    "PERFECT BONUS : +" + comboBonus,
    20,
    95
  );

  textAlign(RIGHT, CENTER);

  text(
    "TIME : " +
    nf(
      max(0, gameDurationMs - songElapsed)
      / 1000.0,
      0,
      1
    ) + "s",
    width - 20,
    35
  );

  text(
    difficultyNames[difficulty],
    width - 20,
    65
  );

  text(
    "BPM : 120",
    width - 20,
    95
  );

  textAlign(CENTER, CENTER);
}

// ==========================================
// 繪製四個軌道
// ==========================================


void drawLanes() {

  for (int i = 0; i < 4; i++) {

    stroke(70, 80, 110);
    strokeWeight(2);

    line(
      laneX[i],
      laneTop,
      laneX[i],
      judgmentY + 40
    );

    noStroke();

    fill(laneColors[i]);
    textSize(17);

    text(
      laneNames[i],
      laneX[i],
      135
    );
  }

  // 判定線
  stroke(255);
  strokeWeight(3);

  line(
    90,
    judgmentY,
    510,
    judgmentY
  );

  noStroke();
  fill(255);
  textSize(14);

  text(
    "HIT LINE",
    width / 2,
    judgmentY + 55
  );

  // 離開遊戲提示
  fill(160, 170, 190);
  textSize(15);

  text(
    "PRESS JOYSTICK OR 'ENTER' TO LEAVE",
    width / 2,
    judgmentY + 80
  );
}


// ==========================================
// 繪製箭頭
// ==========================================

void drawNotes(int elapsed) {

  for (Note n : notes) {

    if (n.judged) {
      continue;
    }

    float timeDifference = n.targetTime - elapsed;
    float y = judgmentY -
      (timeDifference / approachTimes[difficulty]) *
      (judgmentY - laneTop);

    if (n.holdNote) {

      float endY = judgmentY -
        ((n.targetTime + HOLD_DURATION_MS - elapsed) /
        approachTimes[difficulty]) *
        (judgmentY - laneTop);

      // 長按音符以箭頭加上垂直長條呈現
      float headY = n.holdStarted ? judgmentY : y;
      float tailY = endY;

      // 以整段長條的上下邊界判斷是否離開畫面。
      // 舊版只檢查 tailY，會在長按箭頭尚未抵達判定線前
      // 把整個長按音符隱藏，因此畫面看不到長按箭頭。
      float rawBarTop = min(headY, tailY);
      float rawBarBottom = max(headY, tailY);

      if (rawBarBottom < laneTop - 45 ||
          rawBarTop > judgmentY + 45) {
        continue;
      }

      float barTop = max(laneTop - 35, rawBarTop);
      float barBottom = min(judgmentY + 35, rawBarBottom);

      noStroke();
      fill(laneColors[n.lane], 150);
      rectMode(CENTER);
      rect(laneX[n.lane], (barTop + barBottom) / 2,
        18, max(8, barBottom - barTop), 9);
      rectMode(CORNER);

      if (!n.holdStarted) {
        drawDirectionalArrow(laneX[n.lane], y, n.lane);
      } else {
        drawDirectionalArrow(laneX[n.lane], judgmentY, n.lane);
      }

      fill(255);
      textSize(11);
      text("HOLD", laneX[n.lane], max(laneTop - 20, barTop - 10));

    } else {

      if (y < laneTop - 30 || y > judgmentY + 40) {
        continue;
      }

      drawDirectionalArrow(laneX[n.lane], y, n.lane);
    }
  }
}

// ==========================================
// 繪製方向箭頭
// ==========================================

void drawDirectionalArrow(
  float x,
  float y,
  int direction
) {

  pushMatrix();

  translate(x, y);

  float angle = 0;

  if (direction == 0) {
    angle = -HALF_PI;
  } else if (direction == 1) {
    angle = PI;
  } else if (direction == 2) {
    angle = 0;
  } else if (direction == 3) {
    angle = HALF_PI;
  }

  rotate(angle);

  stroke(laneColors[direction]);
  strokeWeight(9);
  strokeCap(ROUND);

  // 箭頭主體
  line(
    0,
    18,
    0,
    -18
  );

  // 箭頭兩側
  line(
    0,
    -18,
    -13,
    -5
  );

  line(
    0,
    -18,
    13,
    -5
  );

  popMatrix();
}

// ==========================================
// 判斷玩家輸入
// ==========================================

void checkHit(int lane) {

  if (gameState != PLAYING || !musicStarted) {
    return;
  }

  // 長按進行中時，必須維持同一方向，不能用其他方向代替
  if (activeHoldNote != null && lane != activeHoldNote.lane) {
    return;
  }

  int elapsed = millis() - musicStartTime;
  Note closestNote = null;
  float closestDifference = Float.MAX_VALUE;

  for (Note n : notes) {
    if (n.judged || n.holdStarted || n.lane != lane) {
      continue;
    }

    float difference = abs(elapsed - n.targetTime);
    if (difference <= badWindows[difficulty] &&
        difference < closestDifference) {
      closestDifference = difference;
      closestNote = n;
    }
  }

  if (closestNote == null) {
    return;
  }

  int rating;
  if (closestDifference <= perfectWindows[difficulty]) {
    rating = 0; // PERFECT
  } else if (closestDifference <= goodWindows[difficulty]) {
    rating = 1; // GREAT
  } else {
    rating = 2; // GOOD
  }

  if (closestNote.holdNote) {

    // 長按開始：先依按下時機評定一次，後續全部沿用這個評級
    closestNote.holdStarted = true;
    activeHoldNote = closestNote;
    activeHoldRating = rating;
    nextHoldTickTime = (int)closestNote.targetTime + HOLD_TICK_MS;
    holdEndTime = (int)closestNote.targetTime + HOLD_DURATION_MS;

    applyRating(lane, rating);

  } else {

    closestNote.judged = true;
    applyRating(lane, rating);

  }
}

// ==========================================
// 套用一次評級（一般箭頭與長按箭頭共用）
// rating: 0=PERFECT、1=GREAT、2=GOOD
// ==========================================

void applyRating(int lane, int rating) {

  if (rating == 0) {

    perfectCount++;
    combo++;

    if (combo > maxCombo) {
      maxCombo = combo;
    }

    int currentScore = 100 + ((combo - 1) / 5) * 10;
    score += currentScore;

    addJudgment(lane, "PERFECT");
    addBonusText(lane, "+" + currentScore);

    if (combo % 5 == 0) {
      sendArduino("SFX_COMBO");
    } else {
      sendArduino("SFX_PERFECT");
    }

  } else if (rating == 1) {

    goodCount++;
    combo = 0;
    score += 70;

    addJudgment(lane, "GREAT");
    addBonusText(lane, "+70");
    sendArduino("SFX_GOOD");

  } else {

    badCount++;
    combo = 0;
    score += 30;

    addJudgment(lane, "GOOD");
    addBonusText(lane, "+30");
    sendArduino("SFX_BAD");

  }
}

// ==========================================
// 更新長按音符：每 0.3 秒判定一次，結束時再判定一次
// ==========================================

void updateHold(int elapsed) {

  if (activeHoldNote == null) {
    return;
  }

  // 中途放開或方向改變，長按立即中斷
  if (heldLane != activeHoldNote.lane) {

    activeHoldNote.judged = true;
    missCount++;
    combo = 0;

    addJudgment(activeHoldNote.lane, "MISS");
    addBonusText(activeHoldNote.lane, "+0");
    sendArduino("SFX_MISS");

    activeHoldNote = null;
    activeHoldRating = -1;
    return;
  }

  // 持續判定：沿用長按開始時的評級
  while (activeHoldNote != null &&
         nextHoldTickTime < holdEndTime &&
         elapsed >= nextHoldTickTime) {

    applyRating(activeHoldNote.lane, activeHoldRating);
    nextHoldTickTime += HOLD_TICK_MS;

  }

  // 到達長按尾端，再給最後一次評級
  if (activeHoldNote != null && elapsed >= holdEndTime) {

    applyRating(activeHoldNote.lane, activeHoldRating);

    activeHoldNote.judged = true;
    activeHoldNote.holdCompleted = true;

    activeHoldNote = null;
    activeHoldRating = -1;

  }
}

// ==========================================
// MISS 判定
// ==========================================

void checkMiss(int elapsed) {

  for (Note n : notes) {

    if (n.judged || n.holdStarted) {
      continue;
    }

    if (
      elapsed >
      n.targetTime + badWindows[difficulty]
    ) {

      n.judged = true;

      missCount++;

      combo = 0;

      addJudgment(
        n.lane,
        "MISS"
      );

      // MISS 不加分，顯示 +0
      addBonusText(
        n.lane,
        "+0"
      );

      sendArduino("SFX_MISS");

    }
  }
}

// ==========================================
// 判定文字
// ==========================================

void addJudgment(
  int lane,
  String label
) {

  color judgmentColor;

  if (label.equals("PERFECT")) {

    judgmentColor =
      color(255, 215, 70);

  } else if (label.equals("GREAT")) {

    judgmentColor =
      color(80, 230, 140);

  } else if (label.equals("GOOD")) {

    judgmentColor =
      color(255, 150, 60);

  } else {

    judgmentColor =
      color(255, 70, 70);

  }

  judgmentTexts.add(
    new JudgmentText(
      laneX[lane],
      judgmentY - 65,
      label,
      judgmentColor
    )
  );
}

// ==========================================
// 顯示判定文字動畫
// ==========================================

void drawJudgmentTexts() {

  for (
    int i = judgmentTexts.size() - 1;
    i >= 0;
    i--
  ) {

    JudgmentText j =
      judgmentTexts.get(i);

    int elapsed =
      millis() - j.startTime;

    if (elapsed > 800) {

      judgmentTexts.remove(i);
      continue;

    }

    float alpha =
      map(elapsed, 0, 800, 255, 0);

    float y =
      j.y - elapsed * 0.035;

    fill(
      red(j.judgmentColor),
      green(j.judgmentColor),
      blue(j.judgmentColor),
      alpha
    );

    textSize(20);

    text(
      j.label,
      j.x,
      y
    );
  }
}

// ==========================================
// 加分文字
// ==========================================

void addBonusText(
  int lane,
  String label
) {

  bonusTexts.add(
    new BonusText(
      laneX[lane],
      judgmentY - 95,
      label
    )
  );
}

// ==========================================
// 顯示加分動畫
// ==========================================


void drawBonusTexts() {

  for (
    int i = bonusTexts.size() - 1;
    i >= 0;
    i--
  ) {

    BonusText b =
      bonusTexts.get(i);

    int elapsed =
      millis() - b.startTime;

    if (elapsed > 800) {

      bonusTexts.remove(i);
      continue;

    }

    float alpha =
      map(elapsed, 0, 800, 255, 0);

    float y =
      b.y - elapsed * 0.04;

    // 根據評級設定加分文字顏色
    if (b.label.equals("+0")) {

      // MISS：紅色
      fill(255, 70, 70, alpha);

    } else if (b.label.equals("+30")) {

      // GOOD：橘色
      fill(255, 150, 60, alpha);

    } else if (b.label.equals("+70")) {

      // GREAT：綠色
      fill(80, 230, 140, alpha);

    } else {

      // PERFECT：黃色
      fill(255, 215, 70, alpha);

    }

    textSize(17);

    text(
      b.label,
      b.x,
      y
    );
  }
}


// ==========================================
// 遊戲結束
// ==========================================

void endGame() {

  if (gameState != PLAYING) {
    return;
  }

  if (songs[songIndex].isPlaying()) {
    songs[songIndex].stop();
  }

  sendArduino("LED_OFF");

  sendArduino("BUZZER_OFF");

  // 每場遊戲只儲存一次，並依照目前歌曲與難度分類
  if (!scoreSaved) {
    addLeaderboardRecord(
      score,
      songIndex,
      difficulty,
      maxCombo
    );
    scoreSaved = true;
  }

  gameState = RESULT;
}

// ==========================================
// 排行榜畫面
// 左右切換歌曲，上下切換難度
// ==========================================

void drawLeaderboard() {

  background(20, 24, 40);

  fill(255, 215, 70);
  textSize(34);
  text("LEADERBOARD", width / 2, 65);

  fill(255, 210, 80);
  textSize(17);
  text("SONG", width / 2, 125);

  fill(255);
  textSize(21);
  text(songNames[leaderboardSongIndex], width / 2, 158);

  fill(255, 210, 80);
  textSize(17);
  text("DIFFICULTY", width / 2, 205);

  fill(255);
  textSize(21);
  text(difficultyNames[leaderboardDifficulty], width / 2, 238);

  fill(160, 180, 220);
  textSize(13);
  text("LEFT / RIGHT : CHANGE SONG", width / 2, 275);
  text("UP / DOWN : CHANGE DIFFICULTY", width / 2, 297);

  stroke(90, 105, 140);
  line(55, 325, 545, 325);
  noStroke();

  fill(255, 215, 70);
  textSize(15);
  text("RANK", 75, 350);
  text("SCORE", 205, 350);
  text("MAX COMBO", 350, 350);

  ArrayList<ScoreRecord> categoryRecords =
    getCategoryRecords(leaderboardSongIndex, leaderboardDifficulty);

  if (categoryRecords.size() == 0) {
    fill(170, 180, 200);
    textSize(18);
    text("NO RECORDS YET", width / 2, 430);
  } else {
    for (int i = 0; i < categoryRecords.size(); i++) {
      ScoreRecord record = categoryRecords.get(i);
      float y = 385 + i * 25;

      if (i == 0) {
        fill(255, 215, 70);
      } else {
        fill(235);
      }

      textSize(16);
      text(i + 1, 75, y);
      text(record.score, 205, y);
      text(record.maxCombo, 350, y);
    }
  }

  fill(160, 170, 190);
  textSize(14);
  text("PRESS JOYSTICK OR 'ENTER' TO RETURN", width / 2, 650);
}

// 取得指定歌曲與難度的排行榜資料
ArrayList<ScoreRecord> getCategoryRecords(int song, int diff) {

  ArrayList<ScoreRecord> result =
    new ArrayList<ScoreRecord>();

  for (ScoreRecord record : leaderboard) {
    if (record.songIndex == song &&
        record.difficultyIndex == diff) {
      result.add(record);
    }
  }

  return result;
}

// 載入排行榜
void loadLeaderboard() {

  leaderboard.clear();

  String[] lines = loadStrings(leaderboardPath);

  if (lines == null) {
    println("No leaderboard file found. A new one will be created after the first completed game.");
    return;
  }

  for (String line : lines) {
    String[] parts = splitTokens(trim(line), "|");

    if (parts.length < 4) {
      continue;
    }

    try {
      int loadedScore = int(parts[0]);
      int loadedSong = parseSongIndex(parts[1]);
      int loadedDifficulty = parseDifficultyIndex(parts[2]);
      int loadedMaxCombo = int(parts[3]);

      if (loadedSong >= 0 && loadedSong < songNames.length &&
          loadedDifficulty >= 0 && loadedDifficulty < difficultyNames.length) {
        leaderboard.add(new ScoreRecord(
          loadedScore,
          loadedSong,
          loadedDifficulty,
          loadedMaxCombo
        ));
      }
    } catch(Exception e) {
      println("Skipped invalid leaderboard row: " + line);
    }
  }

  sortAndTrimLeaderboard();
  println("Leaderboard loaded. Total records: " + leaderboard.size());
}

// 支援讀取舊版以歌曲名稱儲存的排行榜
int parseSongIndex(String value) {

  try {
    return Integer.parseInt(value);
  } catch(Exception e) {
    for (int i = 0; i < songNames.length; i++) {
      if (songNames[i].equals(value)) {
        return i;
      }
    }
  }

  return -1;
}

// 支援讀取舊版以難度名稱儲存的排行榜
int parseDifficultyIndex(String value) {

  try {
    return Integer.parseInt(value);
  } catch(Exception e) {
    for (int i = 0; i < difficultyNames.length; i++) {
      if (difficultyNames[i].equalsIgnoreCase(value)) {
        return i;
      }
    }
  }

  return -1;
}

// 新增成績
void addLeaderboardRecord(
  int newScore,
  int song,
  int diff,
  int newMaxCombo
) {

  leaderboard.add(new ScoreRecord(
    newScore,
    song,
    diff,
    newMaxCombo
  ));

  sortAndTrimLeaderboard();
  saveLeaderboard();
}

// 各分類分別依分數排序，每組只保留前 10 名
void sortAndTrimLeaderboard() {

  ArrayList<ScoreRecord> trimmed =
    new ArrayList<ScoreRecord>();

  for (int song = 0; song < songNames.length; song++) {
    for (int diff = 0; diff < difficultyNames.length; diff++) {

      ArrayList<ScoreRecord> category =
        getCategoryRecords(song, diff);

      category.sort(new Comparator<ScoreRecord>() {
        public int compare(ScoreRecord a, ScoreRecord b) {
          if (b.score != a.score) {
            return b.score - a.score;
          }
          return b.maxCombo - a.maxCombo;
        }
      });

      int limit = min(category.size(), MAX_RECORDS_PER_CATEGORY);
      for (int i = 0; i < limit; i++) {
        trimmed.add(category.get(i));
      }
    }
  }

  leaderboard.clear();
  leaderboard.addAll(trimmed);

  // 全部紀錄依歌曲、難度及分數整理，確保畫面顯示順序穩定
  leaderboard.sort(new Comparator<ScoreRecord>() {
    public int compare(ScoreRecord a, ScoreRecord b) {
      if (a.songIndex != b.songIndex) {
        return a.songIndex - b.songIndex;
      }
      if (a.difficultyIndex != b.difficultyIndex) {
        return a.difficultyIndex - b.difficultyIndex;
      }
      if (a.score != b.score) {
        return b.score - a.score;
      }
      return b.maxCombo - a.maxCombo;
    }
  });
}

// 儲存排行榜至專案資料夾 leaderboard.txt
void saveLeaderboard() {

  String[] lines = new String[leaderboard.size()];

  for (int i = 0; i < leaderboard.size(); i++) {
    ScoreRecord record = leaderboard.get(i);
    lines[i] = record.score + "|" +
      record.songIndex + "|" +
      record.difficultyIndex + "|" +
      record.maxCombo;
  }

  saveStrings(leaderboardPath, lines);
  println("Leaderboard saved successfully.");
}

// ==========================================
// 結算畫面
// ==========================================

void drawResult() {

  background(20, 24, 40);

  fill(255, 215, 70);
  textSize(36);

  text(
    "RESULT",
    width / 2,
    90
  );

  fill(255);
  textSize(24);

  text(
    songNames[songIndex],
    width / 2,
    155
  );

  textSize(22);

  text(
    "SCORE : " + score,
    width / 2,
    225
  );

  text(
    "MAX COMBO : " + maxCombo,
    width / 2,
    275
  );

  textSize(19);

  fill(255, 215, 70);

  text(
    "PERFECT : " + perfectCount,
    width / 2,
    350
  );

  fill(80, 230, 140);

  text(
    "GREAT : " + goodCount,
    width / 2,
    390
  );

  fill(255, 150, 60);

  text(
    "GOOD : " + badCount,
    width / 2,
    430
  );

  fill(255, 80, 80);

  text(
    "MISS : " + missCount,
    width / 2,
    470
  );

  fill(255);
  textSize(18);

  text(
    "PRESS JOYSTICK OR 'ENTER' TO VIEW LEADERBOARD",
    width / 2,
    570
  );
}

// ==========================================
// 回到選單
// ==========================================

void returnToMenu() {

  if (songs[songIndex].isPlaying()) {
    songs[songIndex].stop();
  }

  sendArduino("LED_OFF");

  sendArduino("BUZZER_OFF");

  musicStarted = false;

  activeHoldNote = null;
  activeHoldRating = -1;
  heldLane = -1;

  notes.clear();

  judgmentTexts.clear();

  bonusTexts.clear();

  gameState = MENU;
}

// ==========================================
// Arduino 指令傳送
// ==========================================

void sendArduino(String command) {

  if (port != null) {

    port.write(command + "\n");

  }
}

// ==========================================
// 接收 Arduino Serial 訊息
// ==========================================

void serialEvent(Serial p) {

  String message =
    p.readStringUntil('\n');

  if (message == null) {
    return;
  }

  message = trim(message);

  if (message.equals("LEFT")) {

    handleDirection(0);

  } else if (message.equals("DOWN")) {

    handleDirection(1);

  } else if (message.equals("UP")) {

    handleDirection(2);

  } else if (message.equals("RIGHT")) {

    handleDirection(3);

  } else if (message.equals("RELEASE")) {

    // 搖桿回到中央，代表玩家放開方向
    heldLane = -1;

  } else if (message.equals("SELECT")) {

    handleSelect();

  }
}

// ==========================================
// 處理方向輸入
// ==========================================

void handleDirection(int lane) {

  if (gameState == MENU) {

    if (lane == 0) {

      songIndex--;

      if (songIndex < 0) {
        songIndex = songNames.length - 1;
      }

    } else if (lane == 3) {

      songIndex++;

      if (songIndex >= songNames.length) {
        songIndex = 0;
      }

    } else if (lane == 2) {

      difficulty++;

      if (difficulty > 2) {
        difficulty = 0;
      }

    } else if (lane == 1) {

      difficulty--;

      if (difficulty < 0) {
        difficulty = 2;
      }

    }

  } else if (gameState == PLAYING) {

    heldLane = lane;
    checkHit(lane);

  } else if (gameState == LEADERBOARD) {

    if (lane == 0) {
      leaderboardSongIndex--;
      if (leaderboardSongIndex < 0) {
        leaderboardSongIndex = songNames.length - 1;
      }
    } else if (lane == 3) {
      leaderboardSongIndex++;
      if (leaderboardSongIndex >= songNames.length) {
        leaderboardSongIndex = 0;
      }
    } else if (lane == 2) {
      leaderboardDifficulty++;
      if (leaderboardDifficulty >= difficultyNames.length) {
        leaderboardDifficulty = 0;
      }
    } else if (lane == 1) {
      leaderboardDifficulty--;
      if (leaderboardDifficulty < 0) {
        leaderboardDifficulty = difficultyNames.length - 1;
      }
    }

  }
}

// ==========================================
// SELECT 按鈕
// ==========================================

void handleSelect() {

  if (gameState == MENU) {

    startGame();

  } else if (gameState == PLAYING) {

    returnToMenu();

  } else if (gameState == RESULT) {

    leaderboardSongIndex = songIndex;
    leaderboardDifficulty = difficulty;
    gameState = LEADERBOARD;

  } else if (gameState == LEADERBOARD) {

    returnToMenu();

  }
}

// ==========================================
// 鍵盤測試
// ==========================================

void keyPressed() {

  // 在主選單按 L 開啟排行榜
  if ((key == 'l' || key == 'L') && gameState == MENU) {
    leaderboardSongIndex = songIndex;
    leaderboardDifficulty = difficulty;
    gameState = LEADERBOARD;
    return;
  }

  if (keyCode == LEFT) {
    if (!keyDown[0]) {
      keyDown[0] = true;
      handleDirection(0);
    }

  } else if (keyCode == DOWN) {
    if (!keyDown[1]) {
      keyDown[1] = true;
      handleDirection(1);
    }

  } else if (keyCode == UP) {
    if (!keyDown[2]) {
      keyDown[2] = true;
      handleDirection(2);
    }

  } else if (keyCode == RIGHT) {
    if (!keyDown[3]) {
      keyDown[3] = true;
      handleDirection(3);
    }

  } else if (key == ' ' || keyCode == ENTER) {

    handleSelect();

  } else if (key == 'r' || key == 'R') {

    if (gameState == PLAYING) {
      returnToMenu();
    }

  }
}

// 鍵盤放開方向鍵時，通知長按判定
void keyReleased() {

  if (keyCode == LEFT) {
    keyDown[0] = false;
    if (heldLane == 0) heldLane = -1;

  } else if (keyCode == DOWN) {
    keyDown[1] = false;
    if (heldLane == 1) heldLane = -1;

  } else if (keyCode == UP) {
    keyDown[2] = false;
    if (heldLane == 2) heldLane = -1;

  } else if (keyCode == RIGHT) {
    keyDown[3] = false;
    if (heldLane == 3) heldLane = -1;
  }
}

// ==========================================
// Note 類別
// ==========================================

class Note {

  int lane;
  float targetTime;
  boolean judged = false;

  boolean holdNote = false;
  boolean holdStarted = false;
  boolean holdCompleted = false;

  Note(int lane, float targetTime) {
    this(lane, targetTime, false);
  }

  Note(int lane, float targetTime, boolean holdNote) {
    this.lane = lane;
    this.targetTime = targetTime;
    this.holdNote = holdNote;
  }
}

// ==========================================
// 判定文字類別
// ==========================================

class JudgmentText {

  float x;
  float y;

  String label;

  color judgmentColor;

  int startTime;

  JudgmentText(
    float x,
    float y,
    String label,
    color judgmentColor
  ) {

    this.x = x;

    this.y = y;

    this.label = label;

    this.judgmentColor = judgmentColor;

    startTime = millis();

  }
}

// ==========================================
// 加分文字類別
// ==========================================

class BonusText {

  float x;
  float y;

  String label;

  int startTime;

  BonusText(
    float x,
    float y,
    String label
  ) {

    this.x = x;

    this.y = y;

    this.label = label;

    startTime = millis();

  }
}

// ==========================================
// 排行榜紀錄類別
// ==========================================

class ScoreRecord {

  int score;
  int songIndex;
  int difficultyIndex;
  int maxCombo;

  ScoreRecord(
    int score,
    int songIndex,
    int difficultyIndex,
    int maxCombo
  ) {
    this.score = score;
    this.songIndex = songIndex;
    this.difficultyIndex = difficultyIndex;
    this.maxCombo = maxCombo;
  }
}
