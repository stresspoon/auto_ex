class AddSenderPasswordToCampaigns < ActiveRecord::Migration[8.0]
  def change
    add_column :campaigns, :sender_password, :string
  end
end
