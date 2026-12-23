# Runs every 15 minutes (config/recurring.yml): settles payments whose webhook
# never arrived and sends payouts whose job gave up or never ran.
class KinkoReconciliationJob < ApplicationJob
  queue_as :default

  def perform
    Payment.reconcile_with_kinko
    Payout.stalled.find_each(&:transfer_later)
  end
end
