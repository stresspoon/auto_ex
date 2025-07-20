import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "selectedSubject", "selectedBody", 
    "selectedSubjectPreview", "selectedBodyPreview",
    "rejectedSubject", "rejectedBody",
    "rejectedSubjectPreview", "rejectedBodyPreview"
  ]

  // Default templates
  defaultTemplates = {
    selection: {
      subject: "🎉 Congratulations! You've been selected for {{campaign}}",
      body: `<h2>Dear {{name}},</h2>
<p>We are thrilled to inform you that you have been <strong>selected</strong> for our <strong>{{campaign}}</strong> campaign!</p>
<p>Your application stood out among many, and we believe you would be a perfect fit for this collaboration.</p>
<h3>Next Steps:</h3>
<ul>
  <li>We will contact you shortly with detailed campaign information</li>
  <li>Please check your email regularly for updates</li>
  <li>Prepare to create amazing content!</li>
</ul>
<p>If you have any questions, please don't hesitate to reach out.</p>
<p>Best regards,<br>The Campaign Team</p>`
    },
    rejection: {
      subject: "Thank you for applying to {{campaign}}",
      body: `<h2>Dear {{name}},</h2>
<p>Thank you for your interest in participating in our <strong>{{campaign}}</strong> campaign.</p>
<p>After careful review of all applications, we regret to inform you that we will not be moving forward with your application at this time.</p>
<p>This decision was difficult as we received many qualified applications. We encourage you to apply for future campaigns that may be a better fit.</p>
<p>We appreciate the time you took to apply and wish you the best in your future endeavors.</p>
<p>Warm regards,<br>The Campaign Team</p>`
    }
  }

  connect() {
    console.log("Email preview controller connected")
    this.updateAllPreviews()
  }

  updatePreview(event) {
    this.updateAllPreviews()
  }

  updateAllPreviews() {
    // Update selected email preview
    if (this.hasSelectedSubjectTarget && this.hasSelectedSubjectPreviewTarget) {
      const subject = this.selectedSubjectTarget.value || "Subject will appear here..."
      this.selectedSubjectPreviewTarget.textContent = this.replaceVariables(subject)
    }

    if (this.hasSelectedBodyTarget && this.hasSelectedBodyPreviewTarget) {
      const editor = this.selectedBodyTarget.editor
      if (editor) {
        const body = editor.getDocument().toString()
        this.selectedBodyPreviewTarget.innerHTML = this.replaceVariables(body) || "Email body will appear here..."
      }
    }

    // Update rejected email preview
    if (this.hasRejectedSubjectTarget && this.hasRejectedSubjectPreviewTarget) {
      const subject = this.rejectedSubjectTarget.value || "Subject will appear here..."
      this.rejectedSubjectPreviewTarget.textContent = this.replaceVariables(subject)
    }

    if (this.hasRejectedBodyTarget && this.hasRejectedBodyPreviewTarget) {
      const editor = this.rejectedBodyTarget.editor
      if (editor) {
        const body = editor.getDocument().toString()
        this.rejectedBodyPreviewTarget.innerHTML = this.replaceVariables(body) || "Email body will appear here..."
      }
    }
  }

  replaceVariables(text) {
    if (!text) return text

    // Sample data for preview
    const variables = {
      name: "John Doe",
      email: "john.doe@example.com",
      campaign: "Summer Fashion 2024",
      result: "selected"
    }

    // Replace variables
    let processedText = text
    Object.keys(variables).forEach(key => {
      const regex = new RegExp(`{{${key}}}`, 'g')
      processedText = processedText.replace(regex, variables[key])
    })

    return processedText
  }

  useDefaultSelection(event) {
    event.preventDefault()
    
    // Set subject
    if (this.hasSelectedSubjectTarget) {
      this.selectedSubjectTarget.value = this.defaultTemplates.selection.subject
    }

    // Set body in Trix editor
    if (this.hasSelectedBodyTarget) {
      const editor = this.selectedBodyTarget.editor
      if (editor) {
        editor.loadHTML(this.defaultTemplates.selection.body)
      }
    }

    // Update previews
    this.updateAllPreviews()
  }

  useDefaultRejection(event) {
    event.preventDefault()
    
    // Set subject
    if (this.hasRejectedSubjectTarget) {
      this.rejectedSubjectTarget.value = this.defaultTemplates.rejection.subject
    }

    // Set body in Trix editor
    if (this.hasRejectedBodyTarget) {
      const editor = this.rejectedBodyTarget.editor
      if (editor) {
        editor.loadHTML(this.defaultTemplates.rejection.body)
      }
    }

    // Update previews
    this.updateAllPreviews()
  }
}