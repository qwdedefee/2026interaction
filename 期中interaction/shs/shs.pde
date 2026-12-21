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
final int RULES = 4;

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

// 長按音符設定：每 300 毫秒判定一次；出現間隔與持續長度隨機
final int HOLD_TICK_MS = 300;
final int HOLD_MIN_INTERVAL = 4;  // 至少間隔 4 個一般箭頭
final int HOLD_MAX_INTERVAL = 7; // 最多間隔 7 個一般箭頭
final int HOLD_MIN_TICKS = 3;     // 最短 0.9 秒（3 次間隔）
final int HOLD_MAX_TICKS = 7;     // 最長 2.1 秒（7 次間隔）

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
  color(255, 75, 190),  // UP：霓虹粉紅，與其他箭頭及判定文字顏色區隔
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
// 第一階段：視覺回饋動畫狀態
// ==========================================

// 各軌道判定線的光效起始時間
int[] laneFlashStart = { -10000, -10000, -10000, -10000 };
color[] laneFlashColor = new color[4];

// 整條判定線的同步閃光
int judgmentLineFlashStart = -10000;
color judgmentLineFlashColor = color(0, 220, 255);

// Combo 數字放大動畫起始時間
int comboPulseStart = -10000;
int comboBreakStart = -10000;

// ==========================================
// Processing setup
// ==========================================

void setup() {

  size(600, 680);

  surface.setTitle("JOYSTICK RHYTHM MASTER");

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

  // 遊戲中由 drawGame() 自己繪製背景，避免重複繪製。
  if (gameState != PLAYING) {
    drawNeonBackground();
  }

  if (gameState == MENU) {
    drawMenu();
  } else if (gameState == PLAYING) {
    drawGame();
  } else if (gameState == RESULT) {
    drawResult();
  } else if (gameState == LEADERBOARD) {
    drawLeaderboard();
  } else if (gameState == RULES) {
    drawRules();
  }
}

// ==========================================
// 霓虹科技風共用繪圖工具
// ==========================================

void drawNeonBackground() {
  background(5, 9, 24);

  // 緩慢移動的網格
  stroke(22, 45, 76, 105);
  strokeWeight(1);
  float shift = (frameCount * 0.35) % 40;
  for (int x = -40; x < width + 40; x += 40) {
    line(x + shift, 0, x + shift, height);
  }
  for (int y = -40; y < height + 40; y += 40) {
    line(0, y + shift, width, y + shift);
  }

  // 背景裝飾光點
  noStroke();
  for (int i = 0; i < 9; i++) {
    float px = (i * 83 + 31) % width;
    float py = (i * 127 + 70) % height;
    float pulse = 3 + 2 * sin(frameCount * 0.035 + i);
    fill(35, 190, 255, 28);
    ellipse(px, py, pulse * 5, pulse * 5);
  }

  // 頂部裝飾光帶
  for (int i = 0; i < 4; i++) {
    stroke(0, 210, 255, 22 - i * 4);
    strokeWeight(8 - i * 2);
    line(0, 5 + i * 3, width, 5 + i * 3);
  }
  noStroke();
}

void neonPanel(float x, float y, float w, float h, color accent) {
  noStroke();
  fill(7, 17, 38, 225);
  rect(x, y, w, h, 14);
  noFill();
  stroke(red(accent), green(accent), blue(accent), 105);
  strokeWeight(1.4);
  rect(x, y, w, h, 14);
  stroke(red(accent), green(accent), blue(accent), 35);
  strokeWeight(5);
  rect(x - 2, y - 2, w + 4, h + 4, 16);
  noStroke();
}

void neonText(String label, float x, float y, float size, color c) {
  textAlign(CENTER, CENTER);
  textSize(size);
  fill(red(c), green(c), blue(c), 55);
  text(label, x + 1, y + 1);
  fill(c);
  text(label, x, y);
}

void neonTag(String label, float x, float y, float w, color c, boolean active) {
  noStroke();
  fill(red(c), green(c), blue(c), active ? 55 : 18);
  rectMode(CENTER);
  rect(x, y, w, 30, 9);
  noFill();
  stroke(red(c), green(c), blue(c), active ? 230 : 75);
  strokeWeight(active ? 2 : 1);
  rect(x, y, w, 30, 9);
  noStroke();
  fill(active ? color(255) : color(155, 175, 205));
  textSize(13);
  text(label, x, y + 1);
  rectMode(CORNER);
}

// ==========================================
// 選單畫面
// ==========================================

void drawMenu() {
  // Logo
  neonText("JOYSTICK", width / 2, 72, 18, color(0, 220, 255));
  neonText("RHYTHM MASTER", width / 2, 112, 34, color(225, 245, 255));
  fill(115, 160, 205);
  textSize(11);
  text("NEON ARCADE EDITION  //  4-DIRECTION RHYTHM", width / 2, 143);

  // Rules shortcut: mouse click or press R
  neonPanel(474, 24, 100, 38, color(255, 90, 190));
  neonText("RULES", 524, 43, 15, color(255, 145, 215));

  // Song selection card
  neonPanel(55, 178, 490, 126, color(0, 205, 255));
  fill(0, 215, 255);
  textSize(13);
  text("01  /  SELECT TRACK", width / 2, 202);
  neonText(songNames[songIndex], width / 2, 240, 25, color(245, 250, 255));
  // 滑鼠歌曲切換按鈕（鍵盤左右鍵與搖桿操作仍保留）
  neonTag("◀", 105, 240, 54, color(0, 205, 255), true);
  neonTag("▶", 495, 240, 54, color(0, 205, 255), true);
  fill(145, 180, 215);
  textSize(11);
  text("CLICK ◀ / ▶  OR  USE LEFT / RIGHT", width / 2, 278);

  // Difficulty selection
  neonPanel(55, 326, 490, 112, color(185, 80, 255));
  fill(205, 125, 255);
  textSize(13);
  text("02  /  SELECT DIFFICULTY", width / 2, 350);
  color[] diffColors = { color(70, 235, 160), color(0, 205, 255), color(255, 90, 175) };
  float[] diffX = { 145, 300, 455 };
  for (int i = 0; i < 3; i++) {
    neonTag(difficultyNames[i], diffX[i], 395, 112, diffColors[i], difficulty == i);
  }
  fill(145, 180, 215);
  textSize(11);
  text("CLICK A DIFFICULTY  OR  USE UP / DOWN", width / 2, 423);

  // 開始遊戲按鈕：滑鼠點擊整個面板即可開始
  neonPanel(90, 462, 420, 74, color(0, 220, 255));
  neonText("START GAME", width / 2, 489, 19, color(255, 255, 255));
  fill(0, 220, 255);
  textSize(12);
  text("CLICK TO START  •  ENTER / JOYSTICK ALSO WORK", width / 2, 515);

  // 可用滑鼠點擊的排行榜按鈕（原本的 L 鍵功能仍保留）
  neonPanel(190, 548, 220, 48, color(255, 190, 70));
  neonText("LEADERBOARD", width / 2, 572, 17, color(255, 215, 110));

  fill(160, 185, 215);
  textSize(12);
  text("CLICK THE BUTTON OR PRESS [ L ]", width / 2, 615);
  text("RULES: CLICK TOP-RIGHT OR PRESS [ R ]", width / 2, 635);
  text("[ ARROW KEYS ] KEYBOARD TEST  •  USE JOYSTICK TO PLAY", width / 2, 653);
  fill(70, 115, 155);
  textSize(10);
  text("JOYSTICK RHYTHM MASTER  /  SYSTEM READY", width / 2, 670);
}

// ==========================================
// RULES SCREEN
// ==========================================

void drawRules() {
  neonPanel(28, 24, 544, 632, color(255, 90, 190));
  neonText("HOW TO PLAY", width / 2, 66, 30, color(255, 125, 205));
  fill(155, 185, 215);
  textSize(11);
  text("JOYSTICK RHYTHM MASTER  /  GAME RULES", width / 2, 92);

  // Controls
  neonPanel(58, 118, 484, 112, color(0, 205, 255));
  neonText("1. CONTROLS", 300, 141, 17, color(0, 225, 255));
  fill(225, 240, 255);
  textSize(13);
  text("Use the joystick to match the falling arrow directions.", width / 2, 171);
  text("You can also use the keyboard arrow keys to play.", width / 2, 196);

  // Timing and scoring
  neonPanel(58, 244, 484, 142, color(185, 80, 255));
  neonText("2. TIMING & SCORING", 300, 267, 17, color(205, 125, 255));
  fill(225, 240, 255);
  textSize(13);
  text("Hit the matching direction when an arrow reaches the", width / 2, 296);
  text("judgment line. Better timing gives you a higher score.", width / 2, 318);
  text("PERFECT: 100 points   |   GREAT: 70 points", width / 2, 346);
  text("GOOD: 30 points   |   MISS: 0 points", width / 2, 369);

  // Combo and hold notes
  neonPanel(58, 400, 484, 112, color(70, 235, 160));
  neonText("3. COMBO & HOLD NOTES", 300, 423, 17, color(90, 240, 170));
  fill(225, 240, 255);
  textSize(13);
  text("PERFECT hits build your Combo. Every 5 Combo adds", width / 2, 452);
  text("a 10-point bonus. Other judgments break the Combo.", width / 2, 474);
  text("For hold notes, keep the matching direction held.", width / 2, 496);

  // Game settings
  neonPanel(58, 520, 484, 76, color(255, 190, 70));
  neonText("4. GAME SETTINGS", 300, 540, 15, color(255, 215, 110));
  fill(225, 240, 255);
  textSize(12);
  text("Each round lasts 60 seconds. Choose a track and difficulty before playing.", width / 2, 562);
  text("Higher difficulties make the arrows faster and timing stricter.", width / 2, 583);

  neonPanel(190, 604, 220, 42, color(255, 190, 70));
  neonText("BACK TO MENU", width / 2, 625, 15, color(255, 215, 110));
  fill(145, 180, 210);
  textSize(10);
  text("CLICK BACK  OR  PRESS ENTER / SPACE / SELECT", width / 2, 661);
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

  for (int i = 0; i < 4; i++) {
    laneFlashStart[i] = -10000;
    laneFlashColor[i] = color(0, 220, 255);
  }
  judgmentLineFlashStart = -10000;
  judgmentLineFlashColor = color(0, 220, 255);
  comboPulseStart = -10000;
  comboBreakStart = -10000;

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
  int nextHoldNoteAt = int(random(HOLD_MIN_INTERVAL, HOLD_MAX_INTERVAL + 1));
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

    // 長按出現頻率隨機：每次長按後，隨機等待 4～7 個一般箭頭
    boolean isHold = generatedNoteCount >= nextHoldNoteAt;

    // 長按長度隨機：0.9～2.1 秒，每 0.3 秒為一個單位
    int holdDuration = 0;
    if (isHold) {
      holdDuration = int(random(HOLD_MIN_TICKS, HOLD_MAX_TICKS + 1)) * HOLD_TICK_MS;
    }

    notes.add(new Note(lane, target, isHold, holdDuration));
    generatedNoteCount++;

    if (isHold) {
      nextAllowedTime =
        target + holdDuration + badWindows[difficulty] + stepTime;
      nextHoldNoteAt = generatedNoteCount +
        int(random(HOLD_MIN_INTERVAL, HOLD_MAX_INTERVAL + 1));
    }
  }
}

// ==========================================
// 遊戲主畫面
// ==========================================

void drawGame() {

  drawNeonBackground();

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
  // Top HUD panels
  neonPanel(12, 12, 190, 112, color(0, 205, 255));
  neonPanel(210, 12, 180, 112, color(185, 80, 255));
  neonPanel(398, 12, 190, 112, color(0, 205, 255));

  textAlign(LEFT, CENTER);
  fill(100, 205, 235);
  textSize(11);
  text("TOTAL SCORE", 27, 34);
  neonText(str(score), 105, 66, 27, color(245, 250, 255));
  fill(100, 205, 235);
  textAlign(LEFT, CENTER);
  textSize(11);
  text("PERFECT BONUS  +" + (combo > 0 ? ((combo - 1) / 5) * 10 : 0), 27, 101);

  neonText("COMBO", 300, 36, 12, color(190, 120, 255));

  // Combo 增加時短暫放大並發出紫色光暈
  int comboElapsed = millis() - comboPulseStart;
  float comboScale = 1.0;
  if (comboElapsed >= 0 && comboElapsed < 260) {
    float t = comboElapsed / 260.0;
    comboScale = 1.0 + 0.42 * sin(PI * t) * (1.0 - t * 0.25);
  }
  float comboAlpha = 0;
  int breakElapsed = millis() - comboBreakStart;
  if (breakElapsed >= 0 && breakElapsed < 300) {
    comboAlpha = map(breakElapsed, 0, 300, 180, 0);
  }
  pushMatrix();
  translate(300, 76);
  scale(comboScale);
  textAlign(CENTER, CENTER);
  textSize(34);
  if (combo > 0) {
    fill(185, 80, 255, 45);
    text(str(combo), 1, 1);
    fill(220, 170, 255, 85);
    text(str(combo), 0, 0);
    fill(255);
    text(str(combo), 0, 0);
  } else {
    fill(255, 110, 110, comboAlpha);
    text("0", 0, 0);
  }
  popMatrix();
  fill(155, 175, 210);
  textSize(10);
  text("MAX " + maxCombo, 300, 103);

  textAlign(RIGHT, CENTER);
  fill(100, 205, 235);
  textSize(11);
  text("TIME LEFT", 573, 34);
  float remaining = max(0, gameDurationMs - songElapsed) / 1000.0;
  neonText(nf(remaining, 0, 1) + "s", 493, 66, 25, color(255, 255, 255));
  fill(160, 185, 215);
  textSize(11);
  text(difficultyNames[difficulty] + "  /  BPM 120", 573, 101);

  // Time progress bar
  float progress = constrain(songElapsed / (float)gameDurationMs, 0, 1);
  noStroke();
  fill(20, 45, 70);
  rect(18, 132, 564, 5, 3);
  fill(0, 210, 255);
  rect(18, 132, 564 * progress, 5, 3);
  textAlign(CENTER, CENTER);
}

// ==========================================
// 繪製四個軌道
// ==========================================


void drawLanes() {
  color[] laneGlow = {
    color(70, 150, 255), color(70, 235, 170),
    color(255, 75, 190), color(220, 100, 255)
  };

  for (int i = 0; i < 4; i++) {
    float x = laneX[i];
    noStroke();
    fill(red(laneGlow[i]), green(laneGlow[i]), blue(laneGlow[i]), 15);
    rect(x - 39, laneTop - 8, 78, judgmentY - laneTop + 48, 12);
    noFill();
    stroke(red(laneGlow[i]), green(laneGlow[i]), blue(laneGlow[i]), 95);
    strokeWeight(1.2);
    rect(x - 39, laneTop - 8, 78, judgmentY - laneTop + 48, 12);
    stroke(red(laneGlow[i]), green(laneGlow[i]), blue(laneGlow[i]), 55);
    line(x - 39, laneTop + 4, x - 39, judgmentY + 40);
    line(x + 39, laneTop + 4, x + 39, judgmentY + 40);
    noStroke();
    fill(laneGlow[i]);
    textSize(12);
    text(laneNames[i], x, 151);
    // Direction glyph
    textSize(17);
    String[] symbols = { "←", "↓", "↑", "→" };
    text(symbols[i], x, 174);
  }

  // 判定線基礎光效
  stroke(0, 210, 255, 35);
  strokeWeight(13);
  line(100, judgmentY, 500, judgmentY);
  stroke(0, 225, 255, 105);
  strokeWeight(6);
  line(100, judgmentY, 500, judgmentY);
  stroke(225, 250, 255);
  strokeWeight(2);
  line(100, judgmentY, 500, judgmentY);

  // 整條判定線同步閃光：命中後先整條亮起，再逐漸回復
  int beamElapsed = millis() - judgmentLineFlashStart;
  if (beamElapsed >= 0 && beamElapsed < 420) {
    float t = beamElapsed / 420.0;
    float fade = 1.0 - t;
    color c = judgmentLineFlashColor;

    // 外層寬光暈
    stroke(red(c), green(c), blue(c), 105 * fade);
    strokeWeight(22 * fade + 2);
    line(100, judgmentY, 500, judgmentY);

    // 中層高亮光束
    stroke(red(c), green(c), blue(c), 210 * fade);
    strokeWeight(9 * fade + 1.5);
    line(100, judgmentY, 500, judgmentY);

    // 中央白色核心線
    stroke(245, 255, 255, 220 * fade);
    strokeWeight(2.5);
    line(100, judgmentY, 500, judgmentY);

    // 沿判定線移動的能量亮點
    float sweepX = map(t, 0, 1, 100, 500);
    noStroke();
    for (int glow = 3; glow >= 0; glow--) {
      fill(red(c), green(c), blue(c), 22 * fade);
      ellipse(sweepX, judgmentY, 18 + glow * 12, 18 + glow * 12);
    }
  }

  // 命中軌道的光波向左右擴散，強度與範圍均比前一版提高
  for (int i = 0; i < 4; i++) {
    int flashElapsed = millis() - laneFlashStart[i];
    if (flashElapsed >= 0 && flashElapsed < 380) {
      float t = flashElapsed / 380.0;
      float spread = 18 + 92 * t;
      float a = 245 * (1.0 - t);
      color c = laneFlashColor[i];

      noFill();
      stroke(red(c), green(c), blue(c), a);
      strokeWeight(5.0 * (1.0 - t) + 0.8);
      line(laneX[i] - spread, judgmentY, laneX[i] + spread, judgmentY);

      // 命中中心的雙層擴散圓環
      stroke(red(c), green(c), blue(c), a * 0.85);
      strokeWeight(2.2);
      ellipse(laneX[i], judgmentY, 28 + 90 * t, 28 + 90 * t);
      stroke(red(c), green(c), blue(c), a * 0.45);
      strokeWeight(1.2);
      ellipse(laneX[i], judgmentY, 16 + 58 * t, 16 + 58 * t);

      noStroke();
      fill(red(c), green(c), blue(c), a * 0.20);
      ellipse(laneX[i], judgmentY, 34 + 65 * t, 34 + 65 * t);
    }
  }
  noStroke();

  neonText("J U D G M E N T", width / 2, judgmentY + 28, 10, color(0, 205, 255));
  fill(135, 165, 195);
  textSize(10);
  text("HOLD THE SAME DIRECTION UNTIL THE HOLD BAR ENDS", width / 2, 625);
  text("ENTER / SELECT : RETURN TO MENU", width / 2, 650);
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
        ((n.targetTime + n.holdDurationMs - elapsed) /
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
      rectMode(CENTER);
      fill(red(laneColors[n.lane]), green(laneColors[n.lane]), blue(laneColors[n.lane]), 35);
      rect(laneX[n.lane], (barTop + barBottom) / 2,
        30, max(12, barBottom - barTop), 12);
      fill(red(laneColors[n.lane]), green(laneColors[n.lane]), blue(laneColors[n.lane]), 175);
      rect(laneX[n.lane], (barTop + barBottom) / 2,
        17, max(8, barBottom - barTop), 8);
      fill(245, 250, 255, 150);
      rect(laneX[n.lane], (barTop + barBottom) / 2,
        3, max(8, barBottom - barTop), 3);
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
  if (direction == 0) angle = -HALF_PI;
  else if (direction == 1) angle = PI;
  else if (direction == 2) angle = 0;
  else if (direction == 3) angle = HALF_PI;
  rotate(angle);

  // Outer glow, colored body, bright center
  stroke(red(laneColors[direction]), green(laneColors[direction]), blue(laneColors[direction]), 45);
  strokeWeight(19);
  strokeCap(ROUND);
  line(0, 18, 0, -18);
  line(0, -18, -13, -5);
  line(0, -18, 13, -5);

  stroke(laneColors[direction]);
  strokeWeight(9);
  line(0, 18, 0, -18);
  line(0, -18, -13, -5);
  line(0, -18, 13, -5);

  stroke(245, 250, 255, 210);
  strokeWeight(2.2);
  line(0, 15, 0, -14);
  line(0, -14, -10, -4);
  line(0, -14, 10, -4);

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
    holdEndTime = (int)closestNote.targetTime + closestNote.holdDurationMs;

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
    comboPulseStart = millis();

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
    if (combo > 0) comboBreakStart = millis();
    combo = 0;
    score += 70;

    addJudgment(lane, "GREAT");
    addBonusText(lane, "+70");
    sendArduino("SFX_GOOD");

  } else {

    badCount++;
    if (combo > 0) comboBreakStart = millis();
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
    if (combo > 0) comboBreakStart = millis();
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

      if (combo > 0) comboBreakStart = millis();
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

  // 判定線光效：使用該軌道下落箭頭的原始顏色
  laneFlashStart[lane] = millis();
  laneFlashColor[lane] = laneColors[lane];
  judgmentLineFlashStart = millis();
  judgmentLineFlashColor = laneColors[lane];
  if (label.equals("MISS") && combo > 0) {
    comboBreakStart = millis();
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

  for (int i = judgmentTexts.size() - 1; i >= 0; i--) {
    JudgmentText j = judgmentTexts.get(i);
    int elapsed = millis() - j.startTime;

    // 判定文字短暫停留後淡出
    int displayDuration = 650;
    if (elapsed > displayDuration) {
      judgmentTexts.remove(i);
      continue;
    }

    float t = constrain(elapsed / (float)displayDuration, 0, 1);
    float alpha = 255 * (1.0 - t);
    float y = j.y - 14 * t;

    // PERFECT 不再放大彈出，改為固定大小、輕微上浮與淡出
    // 其他判定也使用較小幅度的進場變化
    float scaleValue = 1.0;
    if (!j.label.equals("PERFECT") && elapsed < 100) {
      scaleValue = 0.96 + 0.04 * (elapsed / 100.0);
    }

    pushMatrix();
    translate(j.x, y);
    scale(scaleValue);
    textAlign(CENTER, CENTER);
    textSize(j.label.equals("PERFECT") ? 22 : 20);

    // 降低外層光暈強度，讓文字清楚但不刺眼
    fill(red(j.judgmentColor), green(j.judgmentColor), blue(j.judgmentColor), alpha * 0.10);
    text(j.label, 0, 0);
    fill(red(j.judgmentColor), green(j.judgmentColor), blue(j.judgmentColor), alpha);
    text(j.label, 0, 0);
    popMatrix();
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
  neonPanel(28, 24, 544, 632, color(0, 205, 255));
  neonText("LEADERBOARD", width / 2, 66, 30, color(0, 225, 255));
  fill(135, 175, 210);
  textSize(11);
  text("TOP 10  /  PERSONAL BEST RECORDS", width / 2, 91);

  // Song selector
  fill(0, 215, 255);
  textSize(11);
  text("TRACK", width / 2, 125);
  neonText(songNames[leaderboardSongIndex], width / 2, 151, 19, color(245, 250, 255));
  // 可點擊歌曲切換按鈕；鍵盤左右鍵與搖桿仍可使用
  neonTag("◀", 105, 151, 48, color(0, 205, 255), true);
  neonTag("▶", 495, 151, 48, color(0, 205, 255), true);
  fill(145, 180, 210);
  textSize(10);
  text("CLICK ◀ / ▶  OR  USE LEFT / RIGHT", width / 2, 174);

  // Difficulty selector
  color[] diffColors = { color(70, 235, 160), color(0, 205, 255), color(255, 90, 175) };
  float[] dx = { 170, 300, 430 };
  for (int i = 0; i < 3; i++) {
    neonTag(difficultyNames[i], dx[i], 207, 100, diffColors[i], leaderboardDifficulty == i);
  }
  fill(145, 180, 210);
  textSize(10);
  text("CLICK A DIFFICULTY  OR  USE UP / DOWN", width / 2, 235);

  // Table header
  neonPanel(58, 258, 484, 38, color(0, 205, 255));
  fill(0, 220, 255);
  textSize(12);
  text("RANK", 105, 277);
  text("SCORE", 275, 277);
  text("MAX COMBO", 455, 277);

  ArrayList<ScoreRecord> categoryRecords =
    getCategoryRecords(leaderboardSongIndex, leaderboardDifficulty);

  if (categoryRecords.size() == 0) {
    fill(150, 180, 210);
    textSize(17);
    text("NO RECORDS YET", width / 2, 410);
    fill(95, 135, 170);
    textSize(11);
    text("PLAY A ROUND TO SET YOUR FIRST RECORD", width / 2, 440);
  } else {
    for (int i = 0; i < categoryRecords.size(); i++) {
      ScoreRecord record = categoryRecords.get(i);
      float y = 316 + i * 29;
      color rowColor = i == 0 ? color(255, 210, 75) :
                       i == 1 ? color(190, 225, 255) :
                       i == 2 ? color(255, 155, 100) : color(220, 235, 250);
      noStroke();
      fill(10, 28, 55, i % 2 == 0 ? 210 : 135);
      rect(66, y - 12, 468, 25, 6);
      fill(rowColor);
      textSize(14);
      text(i + 1, 105, y);
      text(nf(record.score, 1, 0), 275, y);
      text(record.maxCombo, 455, y);
    }
  }

  // 滑鼠返回按鈕；Enter / SELECT 的舊操作仍保留
  neonPanel(190, 604, 220, 42, color(255, 190, 70));
  neonText("BACK TO MENU", width / 2, 625, 15, color(255, 215, 110));
  fill(145, 180, 210);
  textSize(10);
  text("CLICK BACK  OR  PRESS ENTER / SELECT", width / 2, 661);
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
  neonPanel(35, 28, 530, 624, color(185, 80, 255));
  neonText("RESULT", width / 2, 78, 34, color(0, 225, 255));
  fill(145, 180, 215);
  textSize(11);
  text("PERFORMANCE SUMMARY", width / 2, 105);

  neonText(songNames[songIndex], width / 2, 148, 19, color(245, 250, 255));
  neonTag(difficultyNames[difficulty], width / 2, 180, 115,
    difficulty == 0 ? color(70, 235, 160) : difficulty == 1 ? color(0, 205, 255) : color(255, 90, 175), true);

  // Main score card
  neonPanel(75, 220, 450, 105, color(0, 205, 255));
  fill(110, 195, 225);
  textSize(12);
  text("TOTAL SCORE", width / 2, 245);
  neonText(str(score), width / 2, 282, 34, color(255, 255, 255));

  // Combo card
  neonPanel(75, 342, 210, 76, color(185, 80, 255));
  neonPanel(315, 342, 210, 76, color(0, 205, 255));
  fill(180, 135, 225);
  textSize(11);
  text("MAX COMBO", 180, 362);
  neonText(str(maxCombo), 180, 391, 25, color(255, 255, 255));
  fill(100, 190, 220);
  textSize(11);
  text("PLAY TIME", 420, 362);
  neonText("60 SEC", 420, 391, 23, color(255, 255, 255));

  // Judgment statistics
  neonPanel(75, 435, 450, 115, color(0, 205, 255));
  color[] statColors = { color(255, 215, 70), color(70, 235, 160), color(255, 150, 70), color(255, 80, 110) };
  String[] statNames = { "PERFECT", "GREAT", "GOOD", "MISS" };
  int[] statValues = { perfectCount, goodCount, badCount, missCount };
  for (int i = 0; i < 4; i++) {
    float x = 130 + i * 113;
    fill(statColors[i]);
    textSize(11);
    text(statNames[i], x, 468);
    neonText(str(statValues[i]), x, 510, 22, statColors[i]);
  }

  neonText("PRESS ENTER / SELECT TO VIEW LEADERBOARD", width / 2, 590, 13, color(225, 245, 255));
  fill(120, 155, 190);
  textSize(11);
  text("YOUR SCORE WILL BE SAVED AUTOMATICALLY", width / 2, 620);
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

  } else if (gameState == LEADERBOARD || gameState == RULES) {

    returnToMenu();

  }
}

// ==========================================
// 主畫面與排行榜滑鼠操作
// ==========================================

void mousePressed() {

  if (gameState == MENU) {

    // Open Rules from the top-right button
    if (mouseX >= 474 && mouseX <= 574 && mouseY >= 24 && mouseY <= 62) {
      gameState = RULES;
      return;
    }

    // 歌曲切換：點擊歌曲卡片左右兩側的箭頭
    if (mouseY >= 210 && mouseY <= 270 && mouseX >= 75 && mouseX <= 135) {
      songIndex--;
      if (songIndex < 0) songIndex = songNames.length - 1;
      return;
    }
    if (mouseY >= 210 && mouseY <= 270 && mouseX >= 465 && mouseX <= 525) {
      songIndex++;
      if (songIndex >= songNames.length) songIndex = 0;
      return;
    }

    // 難度選擇：點擊 EASY / NORMAL / HARD
    if (mouseY >= 380 && mouseY <= 410) {
      if (mouseX >= 89 && mouseX <= 201) difficulty = 0;
      else if (mouseX >= 244 && mouseX <= 356) difficulty = 1;
      else if (mouseX >= 399 && mouseX <= 511) difficulty = 2;
      else return;
      return;
    }

    // 開始遊戲：點擊開始面板
    if (mouseX >= 90 && mouseX <= 510 && mouseY >= 462 && mouseY <= 536) {
      startGame();
      return;
    }

    // 開啟排行榜：原有 L 鍵功能保留
    if (mouseX >= 190 && mouseX <= 410 && mouseY >= 548 && mouseY <= 596) {
      leaderboardSongIndex = songIndex;
      leaderboardDifficulty = difficulty;
      gameState = LEADERBOARD;
      return;
    }

  } else if (gameState == LEADERBOARD) {

    // 排行榜歌曲切換
    if (mouseY >= 121 && mouseY <= 180 && mouseX >= 75 && mouseX <= 135) {
      leaderboardSongIndex--;
      if (leaderboardSongIndex < 0) leaderboardSongIndex = songNames.length - 1;
      return;
    }
    if (mouseY >= 121 && mouseY <= 180 && mouseX >= 465 && mouseX <= 525) {
      leaderboardSongIndex++;
      if (leaderboardSongIndex >= songNames.length) leaderboardSongIndex = 0;
      return;
    }

    // 排行榜難度切換
    if (mouseY >= 192 && mouseY <= 222) {
      if (mouseX >= 120 && mouseX <= 220) leaderboardDifficulty = 0;
      else if (mouseX >= 250 && mouseX <= 350) leaderboardDifficulty = 1;
      else if (mouseX >= 380 && mouseX <= 480) leaderboardDifficulty = 2;
      else return;
      return;
    }

    // 返回主畫面
    if (mouseX >= 190 && mouseX <= 410 && mouseY >= 604 && mouseY <= 646) {
      returnToMenu();
      return;
    }

  } else if (gameState == RULES) {

    // Return from Rules using the same button position as Leaderboard
    if (mouseX >= 190 && mouseX <= 410 && mouseY >= 604 && mouseY <= 646) {
      returnToMenu();
      return;
    }
  }
}

// ==========================================
// 鍵盤測試
// ==========================================

void keyPressed() {

  // 在主選單按 R 開啟 Rules
  if ((key == 'r' || key == 'R') && gameState == MENU) {
    gameState = RULES;
    return;
  }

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
  int holdDurationMs = 0;

  Note(int lane, float targetTime) {
    this(lane, targetTime, false, 0);
  }

  Note(int lane, float targetTime, boolean holdNote) {
    this(lane, targetTime, holdNote, 0);
  }

  Note(int lane, float targetTime, boolean holdNote, int holdDurationMs) {
    this.lane = lane;
    this.targetTime = targetTime;
    this.holdNote = holdNote;
    this.holdDurationMs = holdDurationMs;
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
