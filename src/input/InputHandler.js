// Input Handler - User Input Processing

export default class InputHandler {
  constructor(canvas, gameState) {
    this.canvas = canvas;
    this.gameState = gameState;
    
    canvas.addEventListener('click', (e) => this.handleClick(e));
    canvas.addEventListener('mousemove', (e) => this.handleMouseMove(e));
    document.addEventListener('keydown', (e) => this.handleKeyDown(e));
  }
  
  handleClick(event) {
    const rect = this.canvas.getBoundingClientRect();
    const x = event.clientX - rect.left;
    const y = event.clientY - rect.top;
    
    const units = this.gameState.getUnits();
    for (let unit of units) {
      const distance = Math.hypot(unit.x - x, unit.y - y);
      if (distance < 20) {
        this.gameState.selectUnit(unit.id);
        console.log(`Selected unit: ${unit.id}`);
        return;
      }
    }
  }
  
  handleMouseMove(event) {
    // Handle mouse movement
  }
  
  handleKeyDown(event) {
    switch(event.key) {
      case 'Enter':
        console.log('End turn');
        break;
      case 'Escape':
        this.gameState.selectUnit(null);
        break;
    }
  }
  
  update() {
    // Update input state each frame
  }
}