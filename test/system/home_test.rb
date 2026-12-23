require "application_system_test_case"

class HomeTest < ApplicationSystemTestCase
  test "visitor saves a car, and it stays saved after a reload" do
    create_vehicle(create_user)
    visit root_path

    scroll_to find(".vehicle-card__save[aria-pressed=false]", visible: :all)
    find(".vehicle-card__save").click
    assert_selector ".vehicle-card__save[aria-pressed=true]"

    visit root_path
    assert_selector ".vehicle-card__save[aria-pressed=true]", visible: :all
  end

  test "hero layers move apart as the page scrolls" do
    visit root_path
    assert_selector ".hero__car[style*=translate]", visible: :all

    before = layer_offsets
    execute_script "window.scrollTo({ top: 250, behavior: 'instant' })"

    assert_changes_eventually(before) { layer_offsets }
    car, wall = layer_offsets
    assert_operator car, :<, wall
  end

  private

  def layer_offsets
    evaluate_script("['.hero__car', '.hero__wall'].map(s => parseFloat(document.querySelector(s).style.translate.split(' ')[1] || 0))")
  end

  def assert_changes_eventually(before)
    Timeout.timeout(Capybara.default_max_wait_time) { sleep 0.05 until yield != before }
  end
end
