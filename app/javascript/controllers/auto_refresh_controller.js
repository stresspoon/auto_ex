// app/javascript/controllers/auto_refresh_controller.js
import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static values = { url: String, interval: Number }
  
  connect() {
    if (this.hasUrlValue) {
      this.startRefreshing()
    }
  }
  
  disconnect() {
    this.stopRefreshing()
  }
  
  startRefreshing() {
    this.refreshTimer = setInterval(() => {
      this.refresh()
    }, this.intervalValue || 60000) // 기본값 1분
  }
  
  stopRefreshing() {
    if (this.refreshTimer) {
      clearInterval(this.refreshTimer)
    }
  }
  
  async refresh() {
    const frame = this.element.closest('turbo-frame')
    if (frame) {
      await Turbo.visit(this.urlValue, { frame: frame.id })
    }
  }
}