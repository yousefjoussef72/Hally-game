// Game State - Centralized State Management

export default class GameState {
  constructor() {
    this.units = [];
    this.currentTurn = 1;
    this.currentPlayer = 0;
    this.resources = {
      0: { gold: 1000, food: 500, wood: 300 },
      1: { gold: 1000, food: 500, wood: 300 }
    };
    this.selectedUnit = null;
  }
  
  init() {
    // Initialize game state
  }
  
  addUnit(unitData) {
    this.units.push(unitData);
  }
  
  getUnits() {
    return this.units;
  }
  
  setCurrentTurn(turn) {
    this.currentTurn = turn;
  }
  
  getCurrentTurn() {
    return this.currentTurn;
  }
  
  getCurrentPlayer() {
    return this.currentPlayer;
  }
  
  getResources(player) {
    return this.resources[player];
  }
  
  addResources(player, type, amount) {
    if (this.resources[player][type] !== undefined) {
      this.resources[player][type] += amount;
    }
  }
  
  selectUnit(unitId) {
    this.selectedUnit = this.units.find(u => u.id === unitId);
  }
  
  getSelectedUnit() {
    return this.selectedUnit;
  }
}