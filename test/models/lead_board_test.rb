require "test_helper"

class LeadBoardTest < ActiveSupport::TestCase
  test "puts each lead in its stage and counts what is waiting and won" do
    won = Lead.create!(name: "Won", email: "won@example.com", interested_in: [ "SUV" ], distributed_at: Time.current)
    create_accepted_negotiation.update!(lead: won)

    board = LeadBoard.new
    assert_equal [ won ], board.stages["won"]
    assert_equal [ leads(:one) ], board.stages["new"]
    assert_equal Lead::PIPELINE_STAGES, board.stages.keys
    assert_equal 2, board.unassigned
    assert_equal 33, board.win_rate
  end

  test "a finished negotiation can't be moved by hand" do
    lead = leads(:one)
    assert lead.movable?

    create_accepted_negotiation.update!(lead: lead)
    assert_not lead.reload.movable?
  end
end
