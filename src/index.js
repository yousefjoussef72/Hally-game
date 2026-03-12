// Hally Game - Main Entry Point
console.log('🎮 Hally Game Loading...');

import GameEngine from './engine/GameEngine.js';
import GameRenderer from './renderer/GameRenderer.js';
import InputHandler from './input/InputHandler.js';
import GameState from './state/GameState.js';

class HallyGame {
  constructor() {
    this.canvas = document.getElementById('game-canvas');
    this.ctx = this.canvas.getContext('2d');
    
    this.gameState = new GameState();
    this.gameEngine = new GameEngine(this.gameState);
    this.renderer = new GameRenderer(this.ctx, this.gameState);
    this.inputHandler = new InputHandler(this.canvas, this.gameState);
    
    this.isRunning = false;
    this.fps = 60;
    this.frameTime = 1000 / this.fps;
    this.lastTime = 0;
  }
  
  init() {
    console.log('⚙️ Initializing Game...');
    this.gameState.init();
    this.gameEngine.init();
    this.isRunning = true;
    this.gameLoop(0);
  }
  
  gameLoop = (currentTime) => {
    if (this.lastTime === 0) this.lastTime = currentTime;
    const deltaTime = currentTime - this.lastTime;
    
    if (deltaTime >= this.frameTime) {
      this.update(deltaTime / 1000);
      this.render();
      this.lastTime = currentTime;
    }
    
    if (this.isRunning) {
      requestAnimationFrame(this.gameLoop);
    }
  };
  
  update(deltaTime) {
    this.inputHandler.update();
    this.gameEngine.update(deltaTime);
  }
  
  render() {
    this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    this.renderer.render();
  }
  
  pause() {
    this.isRunning = false;
  }
  
  resume() {
    this.isRunning = true;
    this.lastTime = 0;
    requestAnimationFrame(this.gameLoop);
  }
}

// Start game when DOM is loaded
document.addEventListener('DOMContentLoaded', () => {
  const game = new HallyGame();
  game.init();
  window.hallyGame = game; // For debugging
});
