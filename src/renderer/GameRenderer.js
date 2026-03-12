// Game Renderer - Visual Output

export default class GameRenderer {
  constructor(ctx, gameState) {
    this.ctx = ctx;
    this.gameState = gameState;
    this.tileSize = 50;
  }
  
  render() {
    this.renderGrid();
    this.renderUnits();
    this.renderUI();
  }
  
  renderGrid() {
    const mapWidth = 400;
    const mapHeight = 400;
    this.ctx.strokeStyle = '#ccc';
    this.ctx.lineWidth = 1;
    
    for (let x = 0; x < mapWidth; x += this.tileSize) {
      this.ctx.beginPath();
      this.ctx.moveTo(x, 0);
      this.ctx.lineTo(x, mapHeight);
      this.ctx.stroke();
    }
    
    for (let y = 0; y < mapHeight; y += this.tileSize) {
      this.ctx.beginPath();
      this.ctx.moveTo(0, y);
      this.ctx.lineTo(mapWidth, y);
      this.ctx.stroke();
    }
  }
  
  renderUnits() {
    const units = this.gameState.getUnits();
    units.forEach(unit => {
      this.ctx.fillStyle = unit.owner === 0 ? '#3498db' : '#e74c3c';
      this.ctx.beginPath();
      this.ctx.arc(unit.x, unit.y, 15, 0, Math.PI * 2);
      this.ctx.fill();
      
      // Health bar
      this.ctx.fillStyle = '#27ae60';
      this.ctx.fillRect(unit.x - 15, unit.y - 25, 30, 3);
      this.ctx.fillStyle = '#e74c3c';
      this.ctx.fillRect(unit.x - 15, unit.y - 25, (30 * (unit.health / 100)), 3);
    });
  }
  
  renderUI() {
    this.ctx.fillStyle = '#000';
    this.ctx.font = '16px Arial';
    this.ctx.fillText(`Turn: ${this.gameState.getCurrentTurn()}`, 10, 20);
    this.ctx.fillText(`Player: ${this.gameState.getCurrentPlayer() + 1}`, 10, 40);
  }
}