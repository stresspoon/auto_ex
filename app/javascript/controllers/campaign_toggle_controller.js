import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { id: Number }

  connect() {
    console.log("Campaign toggle controller connected for campaign", this.idValue)
  }

  toggle(event) {
    // This method is called when the toggle link is clicked
    // The actual toggle happens through the Rails form submission
    // We can add any client-side effects here if needed
    
    const button = event.currentTarget
    const action = button.textContent.trim()
    
    // Optional: Add loading state
    button.disabled = true
    button.innerHTML = action === 'Activate' ? 'Activating...' : 'Deactivating...'
    
    // The form will submit and page will reload, so we don't need to reset the button
  }
}