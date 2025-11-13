//Map constants
int Tile = 24;
int Rows = 19, Cols = 21;
float EPS = 1.0; //center tolerance (px)

//Ghost constants
int ModeChase = 0;
int ModeScatter = 1;
int ModeFrightened = 2;
int ModeEaten = 3;

//Setup
void settings(){ size(Cols * Tile, Rows * Tile); }

void setup(){
  frameRate(60);
  startLevel(true);
}

void draw(){
  background(20);
  drawMazeAndPellets();
  drawUI();

  if (gameOver){
    drawCentered("GAME OVER – press R to restart", height - 24);
    return;
  }

  if (levelPause){
    drawCentered("READY!", height/2);
    if (millis() - levelPauseStart > 1500) levelPause = false;
    return;
  }

  updateScatterChase();

//End ModeFrightened
  if (millis() > frightenedUntilMs && anyGhostIn(ModeFrightened)) {
    if (scatterPhase) {
      setGhostsFromFrightenedTo(ModeScatter);
    } 
    else {
      setGhostsFromFrightenedTo(ModeChase);
    }
    frightenedChain = 0;
  }

//Pac + ghosts
  pac.handleInputBuffered();
  pac.stepMove();
  handleEating();

  stepGhost(gA, "A");
  stepGhost(gB, "B");

  handleCollisions();

  pac.drawSelf();
  gA.drawSelf();
  gB.drawSelf();

  if (pelletsRemaining == 0) nextLevel();
}

//Input
boolean up=false, down=false, left=false, right=false;

void keyPressed(){
  if (key == CODED){
    if (keyCode == UP)    up = true;
    if (keyCode == DOWN)  down = true;
    if (keyCode == LEFT)  left = true;
    if (keyCode == RIGHT) right = true;
  } else {
    if (key == 'w' || key == 'W') up = true;
    if (key == 's' || key == 'S') down = true;
    if (key == 'a' || key == 'A') left = true;
    if (key == 'd' || key == 'D') right = true;
    if (key == 'r' || key == 'R') restartGame();
  }
}

void keyReleased(){
  if (key == CODED){
    if (keyCode == UP)    up = false;
    if (keyCode == DOWN)  down = false;
    if (keyCode == LEFT)  left = false;
    if (keyCode == RIGHT) right = false;
  } else {
    if (key == 'w' || key == 'W') up = false;
    if (key == 's' || key == 'S') down = false;
    if (key == 'a' || key == 'A') left = false;
    if (key == 'd' || key == 'D') right = false;
  }
}
//Map
int[][] maze = {
  {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
  {1,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,1},
  {1,0,1,1,0,1,1,1,0,1,1,1,0,1,1,1,0,1,1,0,1},
  {1,0,1,1,0,0,0,1,0,0,0,0,0,1,0,0,0,1,1,0,1},
  {1,0,0,0,0,1,0,1,0,1,1,1,0,1,0,1,0,0,0,0,1},
  {1,0,1,1,0,1,0,0,0,1,1,1,0,0,0,1,0,1,1,0,1},
  {1,0,1,1,0,1,1,1,0,0,0,0,0,1,1,1,0,1,1,0,1},
  {1,0,0,0,0,0,0,1,0,1,1,1,0,1,0,0,0,0,0,0,1},
  {1,1,1,1,1,1,0,1,0,1,1,1,0,1,0,1,1,1,1,1,1},
  {1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1},
  {1,1,1,1,1,1,0,1,0,1,1,1,0,1,0,1,1,1,1,1,1},
  {1,0,0,0,0,0,0,1,0,1,1,1,0,1,0,0,0,0,0,0,1},
  {1,0,1,1,0,1,1,1,0,0,0,0,0,1,1,1,0,1,1,0,1},
  {1,0,1,1,0,1,0,0,0,1,1,1,0,0,0,1,0,1,1,0,1},
  {1,0,0,0,0,1,0,1,0,1,1,1,0,1,0,1,0,0,0,0,1},
  {1,0,1,1,0,0,0,1,0,0,0,0,0,1,0,0,0,1,1,0,1},
  {1,0,1,1,0,1,1,1,0,1,1,1,0,1,1,1,0,1,1,0,1},
  {1,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,1},
  {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
};

//Map tiles
class Int2{int r,c; Int2(int r,int c){ this.r=r; this.c=c;}}

//Pac
class Pac{
  int r, c; //current Tile
  int dr=0, dc=0; //current direction
  int wantDr=0, wantDc=0; //buffered input
  float x, y; //pixel position
  float speed = 2; //px/frame

//Next tile targeted
  int tr, tc;          
  boolean hasTarget = false;
 
//Direction faced
  int faceDr=0, faceDc=1;

  Pac(int r, int c){
    this.r = r; this.c = c;
    x = c*Tile + Tile/2f;
    y = r*Tile + Tile/2f;
  }

  boolean atCenterOf(int rr,int cc){
    float cx = cc*Tile + Tile/2.0;
    float cy = rr*Tile + Tile/2.0;
    return abs(x - cx) < EPS && abs(y - cy) < EPS;
  }

  void updateTileFromXY(){
    r = constrain((int)(y / Tile), 0, Rows-1);
    c = constrain((int)(x / Tile), 0, Cols-1);
  }

  void tryStartOrTurn(){
    //See if buffered input is doable
    if (isOpen(r + wantDr, c + wantDc)){
      dr = wantDr; dc = wantDc;
      faceDr = dr; faceDc = dc;
      tr = r + dr; tc = c + dc;
      hasTarget = true;
      return;
    }
    //See if can go straight
    if (isOpen(r + dr, c + dc)){
      tr = r + dr; tc = c + dc;
      hasTarget = true;
      return;
    }
    //Stop
    dr = 0; dc = 0; hasTarget = false;
  }

  void handleInputBuffered(){
    if (up)    { wantDr=-1; wantDc=0; }
    if (down)  { wantDr= 1; wantDc=0; }
    if (left)  { wantDr= 0; wantDc=-1; }
    if (right) { wantDr= 0; wantDc=1; }
  }

  void stepMove(){
    if (atCenterOf(r,c)) tryStartOrTurn();

    if (hasTarget){
      float tx = tc*Tile + Tile/2f;
      float ty = tr*Tile + Tile/2f;
      float dx = tx - x;
      float dy = ty - y;
      float dist = sqrt(dx*dx + dy*dy);

      if (dist <= speed){
        x = tx; y = ty;
        r = tr; c = tc;// arrived
        tryStartOrTurn(); //queue next step immediately
      } else {
        x += (dx / dist) * speed;
        y += (dy / dist) * speed;
      }
    } else {
      updateTileFromXY();
    }
  }

  void drawSelf(){
    noStroke(); fill(255,234,79);
    ellipse(x, y, Tile*0.8, Tile*0.8);
  }
}

//Ghosts
class Ghost {
  String name;
  int r,c,dr=0,dc=0,lastDr=0,lastDc=0;
  float x,y,speed=1.6, normalSpeed=1.6, frightenedSpeed=1.2, eatenSpeed=2.2;
  int scatterR, scatterC;
  int mode = ModeScatter;

  Ghost(String name,int r,int c,int sr,int sc){
    this.name=name; this.r=r; this.c=c; scatterR=sr; scatterC=sc;
    x = c*Tile + Tile/2f; y = r*Tile + Tile/2f;
  }

  boolean atCenterOf(int rr,int cc){
    float cx = cc*Tile + Tile/2.0;
    float cy = rr*Tile + Tile/2.0;
    return abs(x - cx) < EPS && abs(y - cy) < EPS;
  }

  void updateSpeed(){
    if (mode==ModeFrightened) speed = frightenedSpeed;
    else if (mode==ModeEaten) speed = eatenSpeed;
    else speed = normalSpeed;
  }

  void decideAndTurn(Int2 target){
    if (!atCenterOf(r,c)) return;

    ArrayList<Int2> ns = neighbors(r,c), cand = new ArrayList<Int2>();
    for (Int2 n: ns){
      int ndr=n.r-r, ndc=n.c-c;
      if (ndr == -lastDr && ndc == -lastDc && ns.size() > 1) continue; //avoid immediate reverse
      cand.add(n);
    }
    if (cand.isEmpty()) cand = ns;

    Int2 next;
    if (mode==ModeFrightened) next = cand.get((int)random(cand.size()));
    else next = bestNextStepToward(new Int2(r,c), target, cand);

    lastDr = next.r - r; lastDc = next.c - c;
    dr = lastDr; dc = lastDc;
  }

  void move(){
    if (atCenterOf(r,c) && !isOpen(r+dr, c+dc)){
      dr = 0; dc = 0;
    }

    float tx = (c+dc)*Tile + Tile/2f; // next Tile center (x from column)
    float ty = (r+dr)*Tile + Tile/2f; // next Tile center (y from row)
    float dx = tx - x, dy = ty - y;
    float dist = sqrt(dx*dx + dy*dy);

    if (dist <= speed){
      x = tx; y = ty;
      r += dr; c += dc;
    } else {
      x += (dx / dist) * speed;
      y += (dy / dist) * speed;
    }
  }

  void drawSelf(){
    noStroke();
    if (mode==ModeFrightened) fill(0,200,255);
    else if (mode==ModeEaten) fill(220);
    else if (name.equals("A")) fill(255,64,64);
    else                       fill(255,128,192);
    ellipse(x, y, Tile*0.8, Tile*0.8);
  }
}

//Game State
Pac pac;
Ghost gA, gB;

int level=1, score=0, lives=3;
boolean gameOver=false, levelPause=false;
int levelPauseStart=0;

boolean[][] pellets = new boolean[Rows][Cols];
boolean[][] power   = new boolean[Rows][Cols];
int pelletsRemaining = 0;

int HOUSE_R = 9, HOUSE_C = 10; //ghost house target

//Timers
int lastModeFlipMs = 0; boolean scatterPhase = false;
int frightenedUntilMs = 0, frightenedChain = 0;

//Flow
void restartGame(){
  level=1; score=0; lives=3; gameOver=false;
  startLevel(true);
}

void startLevel(boolean resetTimers){
  initPellets();
  initActors();
  levelPause = true;
  levelPauseStart = millis();

  if (resetTimers){
    lastModeFlipMs = millis();
    scatterPhase = false;
    frightenedUntilMs = 0;
    frightenedChain = 0;
  }
}

void nextLevel(){
  level++;
  pac.speed += 0.10;
  gA.normalSpeed += 0.08;
  gB.normalSpeed += 0.08;
  startLevel(false);
}

void loseLife(){
  lives--;
  if (lives <= 0){ gameOver = true; return; }
  initActors();
  levelPause = true;
  levelPauseStart = millis();
}

//Init
void initPellets(){
  pelletsRemaining = 0;
  for (int r=0;r<Rows;r++) for (int c=0;c<Cols;c++){
    boolean open = maze[r][c]==0;
    pellets[r][c] = power[r][c] = false;
    if (open && !isHouseCell(r,c)){ pellets[r][c]=true; pelletsRemaining++; }
  }
  placePowerIfOpen(1,1);
  placePowerIfOpen(1,Cols-2);
  placePowerIfOpen(Rows-2,1);
  placePowerIfOpen(Rows-2,Cols-2);
}
boolean isHouseCell(int r,int c){ return abs(r - HOUSE_R) <= 1 && abs(c - HOUSE_C) <= 1; }
void placePowerIfOpen(int r,int c){ if (isOpen(r,c) && pellets[r][c]) power[r][c] = true; }

void initActors(){
  pac = new Pac(15,10);
  gA = new Ghost("A", 9, 10, 1, 1);
  gB = new Ghost("B", 9, 11, 1, Cols-2);
  int startMode;
  if (scatterPhase) startMode = ModeScatter;
  else startMode = ModeChase;
  gA.mode = startMode;
  gB.mode = startMode;
}

//Rendering
void drawMazeAndPellets(){
  noStroke();
  for (int r=0;r<Rows;r++) for (int c=0;c<Cols;c++){
    if (maze[r][c]==1){ fill(30,80,200); rect(c*Tile, r*Tile, Tile, Tile); }
    else {
      fill(0); rect(c*Tile, r*Tile, Tile, Tile);
      if (pellets[r][c]){
        if (power[r][c]){ fill(240,160,240); ellipse(c*Tile+Tile/2f, r*Tile+Tile/2f, 8, 8); }
        else { fill(240); ellipse(c*Tile+Tile/2f, r*Tile+Tile/2f, 4, 4); }
      }
    }
  }
}
void drawUI(){
  fill(255); textAlign(LEFT,TOP); textSize(16);
  text("Score: " + score, 8, 4);
  text("Lives: " + lives, 120, 4);
  text("Level: " + level, 220, 4);
}
void drawCentered(String s, float y){
  fill(255); textAlign(CENTER,CENTER); textSize(22); text(s, width/2f, y);
}

//Mechanics
void updateScatterChase(){
  int now = millis();
  if (now - lastModeFlipMs > 7000){
    scatterPhase = !scatterPhase;
    lastModeFlipMs = now;
    if (!anyGhostIn(ModeFrightened)){
      int m;
      if (scatterPhase) m = ModeScatter;
      else  m = ModeChase;
      gA.mode = m; gB.mode = m;
    }
  }
}
boolean anyGhostIn(int mode){ return gA.mode==mode || gB.mode==mode; }
void setGhostsFromFrightenedTo(int mode){
  if (gA.mode==ModeFrightened) gA.mode = mode;
  if (gB.mode==ModeFrightened) gB.mode = mode;
}

void handleEating(){
  if (pac.atCenterOf(pac.r, pac.c)){
    int r = pac.r, c = pac.c;
    if (pellets[r][c]){
      pellets[r][c] = false; pelletsRemaining--;
      if (power[r][c]){
        score += 50;
        frightenedUntilMs = millis() + 7000;
        frightenedChain = 0;
        if (gA.mode != ModeEaten) gA.mode = ModeFrightened;
        if (gB.mode != ModeEaten) gB.mode = ModeFrightened;
      } else score += 10;
    }
  }
}

void stepGhost(Ghost g, String type){
  Int2 target;
  if (g.mode == ModeEaten) {
    target = new Int2(HOUSE_R, HOUSE_C);
  } else if (g.mode == ModeFrightened) {
    target = randomOpenCell();
  } else if (g.mode == ModeScatter) {
    target = new Int2(g.scatterR, g.scatterC);
  } else {
    if (type.equals("A")) target = new Int2(pac.r, pac.c);
    else {
      int tr = pac.r + 4*pac.faceDr;
      int tc = pac.c + 4*pac.faceDc;
      if (!isOpen(tr,tc)) { tr = pac.r; tc = pac.c; }
      target = new Int2(tr, tc);
    }
  }

  g.updateSpeed();
  g.decideAndTurn(target);
  g.move();

  //Eaten ghost revives at house
  if (g.mode == ModeEaten && g.atCenterOf(g.r, g.c) && g.r==HOUSE_R && g.c==HOUSE_C){
    if (scatterPhase) g.mode = ModeScatter;
    else g.mode = ModeChase;
  }
}

void handleCollisions(){
  float hit = Tile * 0.6;
  if (dist(gA.x,gA.y,pac.x,pac.y) < hit) resolveGhostHit(gA);
  if (dist(gB.x,gB.y,pac.x,pac.y) < hit) resolveGhostHit(gB);
}

void resolveGhostHit(Ghost g){
  if (g.mode == ModeFrightened){
    int pts = (int)(200 * pow(2, frightenedChain));
    if (pts > 1600) pts = 1600;
    score += pts;
    frightenedChain++;
    g.mode = ModeEaten;
  } else if (g.mode != ModeEaten){
    loseLife();
  }
}

//Pathfinding
boolean inBounds(int r,int c){ return r>=0 && r<Rows && c>=0 && c<Cols; }
boolean isOpen(int r,int c){ return inBounds(r,c) && maze[r][c]==0; }

ArrayList<Int2> neighbors(int r,int c){
  ArrayList<Int2> ns = new ArrayList<Int2>();
  int[][] dirs = {{-1,0},{1,0},{0,-1},{0,1}};
  for (int[] d: dirs){
    int nr = r + d[0], nc = c + d[1];
    if (isOpen(nr,nc)) ns.add(new Int2(nr,nc));
  }
  return ns;
}

Int2 randomOpenCell(){
  for (int tries=0; tries<500; tries++){
    int rr=(int)random(Rows), cc=(int)random(Cols);
    if (isOpen(rr,cc)) return new Int2(rr,cc);
  }
  return new Int2(pac.r, pac.c);
}

//BFS
Int2 bestNextStepToward(Int2 start, Int2 goal, ArrayList<Int2> candidates){
  boolean[][] seen = new boolean[Rows][Cols];
  Int2[][] parent = new Int2[Rows][Cols];
  ArrayList<Int2> q = new ArrayList<Int2>();
  q.add(start); seen[start.r][start.c] = true;
  int qi=0; boolean found=false;
  while (qi<q.size()){
    Int2 cur=q.get(qi++);
    if (cur.r==goal.r && cur.c==goal.c){ found=true; break; }
    for (Int2 n: neighbors(cur.r,cur.c)){
      if (!seen[n.r][n.c]){ seen[n.r][n.c]=true; parent[n.r][n.c]=cur; q.add(n); }
    }
  }
  if (found){
    Int2 cur=goal;
    while (parent[cur.r][cur.c]!=null &&
           !(parent[cur.r][cur.c].r==start.r && parent[cur.r][cur.c].c==start.c)){
      cur = parent[cur.r][cur.c];
    }
    for (Int2 cand: candidates) if (cand.r==cur.r && cand.c==cur.c) return cand;
  }
  Int2 best=candidates.get(0); int bestD=manhattan(best,goal);
  for (Int2 cand: candidates){ int d=manhattan(cand,goal); if (d<bestD){best=cand; bestD=d;} }
  return best;
}
int manhattan(Int2 a, Int2 b){ return abs(a.r-b.r) + abs(a.c-b.c); }
