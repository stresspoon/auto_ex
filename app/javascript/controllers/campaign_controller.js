// app/javascript/controllers/campaign_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["statValue", "card"]
  
  connect() {
    // 5초마다 통계 업데이트
    this.refreshStats()
    this.statsInterval = setInterval(() => {
      this.refreshStats()
    }, 5000)
  }
  
  disconnect() {
    if (this.statsInterval) {
      clearInterval(this.statsInterval)
    }
  }
  
  async refreshStats() {
    try {
      const response = await fetch('/api/v1/campaigns', {
        headers: {
          'Accept': 'application/json',
          'X-CSRF-Token': document.querySelector('[name="csrf-token"]').content
        }
      })
      
      if (response.ok) {
        const data = await response.json()
        this.updateStats(data)
      }
    } catch (error) {
      console.error('Failed to refresh stats:', error)
    }
  }
  
  updateStats(data) {
    // 통계 업데이트
    if (data.today_applicants !== undefined) {
      const todayElement = document.querySelector('[data-stat="today-applicants"]')
      if (todayElement) {
        todayElement.textContent = `${data.today_applicants}명`
        this.animateValue(todayElement)
      }
    }
    
    if (data.selection_rate !== undefined) {
      const rateElement = document.querySelector('[data-stat="selection-rate"]')
      if (rateElement) {
        rateElement.textContent = `${data.selection_rate}%`
      }
    }
    
    if (data.active_campaigns !== undefined) {
      const activeElement = document.querySelector('[data-stat="active-campaigns"]')
      if (activeElement) {
        activeElement.textContent = `${data.active_campaigns}개`
      }
    }
  }
  
  animateValue(element) {
    element.classList.add('loading')
    setTimeout(() => {
      element.classList.remove('loading')
    }, 1500)
  }
}