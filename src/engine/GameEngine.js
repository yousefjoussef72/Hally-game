// Game Engine - Core Game Logic

export default class GameEngine {
  constructor(gameState) {
    this.gameState = gameState;
    this.turn = 1;
    this.currentPlayer = 0;
  }
  
  init() {
    this.setupInitialUnits();
    this.gameState.setCurrentTurn(this.turn);
  }
  
  setupInitialUnits() {
    // Player 1 units
    this.gameState.addUnit({
      id: 'unit_1',
      type: 'infantry',
      owner: 0,
      x: 50,
      y: 50,
      health: 100,
      attack: 15,
      defense: 10,
      speed: 5
    });
    
    // Player 2 units
    this.gameState.addUnit({
      id: 'unit_2',
      type: 'cavalry',
      owner: 1,
      x: 350,
      y: 350,
      health: 80,
      attack: 20,
      defense: 8,
      speed: 8
    });
  }
  
  update(deltaTime) {
    this.updateUnits(deltaTime);
    this.checkCollisions();
  }
  
  updateUnits(deltaTime) {
    const units = this.gameState.getUnits();
    units.forEach(unit => {
      if (unit.moving) {
        unit.x += unit.velocityX * deltaTime;
        unit.y += unit.velocityY * deltaTime;
      }
    });
  }
  
  checkCollisions() {
    // Collision detection logic
  }
  
  nextTurn() {
    this.currentPlayer = (this.currentPlayer + 1) % 2;
    this.turn++;
    this.gameState.setCurrentTurn(this.turn);
  }
  
  endTurn() {
    this.nextTurn();
  }
}