#[test_only]
module task_reward::task_reward_tests;

use task_reward::task_reward::{Self, TaskRewardAdmin, Task};
use sui::test_scenario::{Self, Scenario};

const ADMIN: address = @0xAD;
const USER1: address = @0x11;
const USER2: address = @0x22;
const USER3: address = @0x33;

// ============================================================================
// Test Helpers
// ============================================================================

#[test_only]
fun setup_test(): Scenario {
    let mut scenario = test_scenario::begin(ADMIN);
    let otw = task_reward::create_otw();
    task_reward::init_for_testing(otw, test_scenario::ctx(&mut scenario));
    scenario
}

#[test_only]
fun create_test_task(
    admin: &mut TaskRewardAdmin,
    title: vector<u8>,
    description: vector<u8>,
    reward_points: u64,
    scenario: &mut Scenario
) {
    let sender = test_scenario::ctx(scenario);
    task_reward::create_task(admin, title, description, reward_points, sender);
}

// ============================================================================
// Tests - Happy Path
// ============================================================================

#[test]
fun test_create_task_success() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // Switch to USER1
    test_scenario::next_tx(&mut scenario, USER1);
    
    // Create a task
    create_test_task(
        &mut admin,
        b"Test Task",
        b"This is a test task",
        50,
        &mut scenario
    );
    
    // Verify task was created
    let task = test_scenario::take_from_sender<Task>(&mut scenario);
    let task_id = sui::object::id(&task);
    assert!(task_id != sui::object::id_from_address(@0x0), 0);
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
fun test_assign_task_success() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(
        &mut admin,
        b"Assignable Task",
        b"Task to be assigned",
        75,
        &mut scenario
    );
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // USER1 assigns task to USER2
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    
    // Verify assignment
    assert!(task_reward::is_task_assigned(&task), 0);
    assert!(task_reward::get_task_assignee(&task) == USER2, 0);
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
fun test_complete_task_success() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(
        &mut admin,
        b"Complete Task",
        b"Task to be completed",
        100,
        &mut scenario
    );
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // USER1 assigns task to USER2
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // USER2 completes the task
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    
    // Verify completion
    assert!(task_reward::is_task_completed(&task), 0);
    assert!(task_reward::get_task_status(&task) == 1, 0);
    
    // Verify user stats
    let (tasks_completed, points, level) = task_reward::get_user_stats(&admin, USER2);
    assert!(tasks_completed == 1, 0);
    assert!(points == 100, 0);
    assert!(level == 2, 0); // 100 points = level 2
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
fun test_level_up_on_completion() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task with 100 points
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(
        &mut admin,
        b"Level Up Task",
        b"Task that triggers level up",
        100,
        &mut scenario
    );
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // Assign to USER2
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // USER2 completes the task
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    
    // Verify level up (100 points should give level 2)
    let level = task_reward::get_user_level(&admin, USER2);
    assert!(level == 2, 0);
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
fun test_multiple_tasks_completion() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates multiple tasks
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task 1", b"First task", 50, &mut scenario);
    let mut task1 = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task1, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task1);
    
    create_test_task(&mut admin, b"Task 2", b"Second task", 75, &mut scenario);
    let mut task2 = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task2, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task2);
    
    // USER2 completes both tasks
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task1 = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task1, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task1);
    
    let mut task2 = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task2, test_scenario::ctx(&mut scenario));
    
    // Verify cumulative stats
    let (tasks_completed, points, level) = task_reward::get_user_stats(&admin, USER2);
    assert!(tasks_completed == 2, 0);
    assert!(points == 125, 0);
    assert!(level == 2, 0); // 125 points = level 2
    
    test_scenario::return_to_sender(&mut scenario, task2);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

// ============================================================================
// Tests - Failure Cases
// ============================================================================

#[test]
#[expected_failure(abort_code = task_reward::EUnauthorized)]
fun test_assign_task_unauthorized() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(
        &mut admin,
        b"Unauthorized Assign",
        b"Task",
        50,
        &mut scenario
    );
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // USER2 tries to assign (should fail - only creator can assign)
    test_scenario::next_tx(&mut scenario, USER2);
    task_reward::assign_task(&mut admin, &mut task, USER3, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
#[expected_failure(abort_code = task_reward::ETaskAlreadyCompleted)]
fun test_complete_already_completed_task() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates and assigns task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task", b"Description", 50, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // USER2 completes the task
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // Try to complete again (should fail)
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
#[expected_failure(abort_code = task_reward::ETaskNotAssigned)]
fun test_complete_unassigned_task() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task but doesn't assign it
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Unassigned Task", b"Description", 50, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // USER2 tries to complete unassigned task (should fail)
    test_scenario::next_tx(&mut scenario, USER2);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
#[expected_failure(abort_code = task_reward::ETaskAlreadyAssigned)]
fun test_assign_already_assigned_task() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates and assigns task to USER2
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task", b"Description", 50, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    
    // Try to assign again to USER3 (should fail)
    task_reward::assign_task(&mut admin, &mut task, USER3, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
#[expected_failure(abort_code = task_reward::EInvalidAssignee)]
fun test_assign_task_to_creator() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task", b"Description", 50, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // Try to assign to self (should fail)
    task_reward::assign_task(&mut admin, &mut task, USER1, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
#[expected_failure(abort_code = task_reward::EUnauthorized)]
fun test_complete_task_wrong_user() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates and assigns task to USER2
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task", b"Description", 50, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // USER3 tries to complete (should fail - only assignee can complete)
    test_scenario::next_tx(&mut scenario, USER3);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

// ============================================================================
// Tests - Getter Functions
// ============================================================================

#[test]
fun test_getter_functions() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates a task
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(
        &mut admin,
        b"Getter Test Task",
        b"Testing getter functions",
        150,
        &mut scenario
    );
    let task = test_scenario::take_from_sender<Task>(&mut scenario);
    
    // Test all getters
    assert!(task_reward::get_task_reward_points(&task) == 150, 0);
    assert!(task_reward::get_task_creator(&task) == USER1, 0);
    assert!(task_reward::is_task_pending(&task), 0);
    assert!(!task_reward::is_task_completed(&task), 0);
    assert!(!task_reward::is_task_assigned(&task), 0);
    assert!(task_reward::get_task_assignee(&task) == @0x0, 0);
    
    test_scenario::return_to_sender(&mut scenario, task);
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}

#[test]
fun test_user_stats_getters() {
    let mut scenario = setup_test();
    let mut admin = test_scenario::take_shared<TaskRewardAdmin>(&mut scenario);
    
    // USER1 creates and assigns task to USER2
    test_scenario::next_tx(&mut scenario, USER1);
    create_test_task(&mut admin, b"Task", b"Description", 200, &mut scenario);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::assign_task(&mut admin, &mut task, USER2, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // USER2 completes task
    test_scenario::next_tx(&mut scenario, USER2);
    let mut task = test_scenario::take_from_sender<Task>(&mut scenario);
    task_reward::complete_task(&mut admin, &mut task, test_scenario::ctx(&mut scenario));
    test_scenario::return_to_sender(&mut scenario, task);
    
    // Test user stat getters
    assert!(task_reward::get_user_tasks_completed(&admin, USER2) == 1, 0);
    assert!(task_reward::get_user_points(&admin, USER2) == 200, 0);
    assert!(task_reward::get_user_level(&admin, USER2) == 3, 0); // 200 points = level 3
    
    // Test for non-existent user (should return defaults)
    assert!(task_reward::get_user_tasks_completed(&admin, USER3) == 0, 0);
    assert!(task_reward::get_user_points(&admin, USER3) == 0, 0);
    assert!(task_reward::get_user_level(&admin, USER3) == 1, 0);
    
    test_scenario::return_shared(admin);
    test_scenario::end(scenario);
}
