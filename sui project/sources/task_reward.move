/// Task Management & Reward System
/// A system where users can create tasks, complete them, and earn rewards
module task_reward::task_reward;

use sui::event;
use sui::object::{Self, UID, ID};
use sui::table::{Self, Table};
use sui::transfer;
use sui::tx_context::{Self, TxContext};
use sui::package;
use std::string::{Self, String};
use std::option::{Self, Option};
use std::vector;
use sui::display;

// ============================================================================
// Errors
// ============================================================================

const ETaskNotFound: u64 = 0;
const ETaskAlreadyCompleted: u64 = 1;
const ETaskNotAssigned: u64 = 2;
const EUnauthorized: u64 = 3;
const ETaskAlreadyAssigned: u64 = 4;
const EInvalidAssignee: u64 = 5;
const EInsufficientPoints: u64 = 6;

// ============================================================================
// Constants
// ============================================================================

/// Points required per level (100 points = level 2, 200 = level 3, etc.)
const POINTS_PER_LEVEL: u64 = 100;

/// Status values
const STATUS_PENDING: u8 = 0;
const STATUS_COMPLETED: u8 = 1;

// ============================================================================
// Events
// ============================================================================

/// Emitted when a new task is created
public struct TaskCreated has copy, drop {
    task_id: ID,
    creator: address,
    title: String,
    reward_points: u64,
}

/// Emitted when a task is assigned to a user
public struct TaskAssigned has copy, drop {
    task_id: ID,
    assignee: address,
    creator: address,
}

/// Emitted when a task is completed
public struct TaskCompleted has copy, drop {
    task_id: ID,
    assignee: address,
    reward_points: u64,
    new_level: u8,
}

/// Emitted when a user levels up
public struct UserLeveledUp has copy, drop {
    user: address,
    old_level: u8,
    new_level: u8,
    total_points: u64,
}

// ============================================================================
// Structs
// ============================================================================

/// Task status enum
public struct Status has copy, drop, store {
    value: u8,
}

/// Task struct
public struct Task has key, store {
    id: UID,
    title: String,
    description: String,
    reward_points: u64,
    status: Status,
    creator: address,
    assignee: Option<address>,
}

/// User profile tracking statistics
public struct UserProfile has store {
    total_tasks_completed: u64,
    total_points_earned: u64,
    level: u8,
}

/// Shared state containing all user profiles
public struct TaskRewardAdmin has key {
    id: UID,
    user_profiles: Table<address, UserProfile>,
}

/// One Time Witness
public struct TASK_REWARD has drop {}

// ============================================================================
// Status Helpers
// ============================================================================

fun status_pending(): Status {
    Status { value: STATUS_PENDING }
}

fun status_completed(): Status {
    Status { value: STATUS_COMPLETED }
}

fun is_pending(status: &Status): bool {
    status.value == STATUS_PENDING
}

fun is_completed(status: &Status): bool {
    status.value == STATUS_COMPLETED
}

// ============================================================================
// Initialization
// ============================================================================

/// Initialize the module and create the shared admin object
fun init(otw: TASK_REWARD, ctx: &mut TxContext) {
    init_internal(otw, ctx);
}

#[test_only]
public fun init_for_testing(otw: TASK_REWARD, ctx: &mut TxContext) {
    init_internal(otw, ctx);
}

#[test_only]
public fun create_otw(): TASK_REWARD {
    TASK_REWARD {}
}

fun init_internal(otw: TASK_REWARD, ctx: &mut TxContext) {
    let admin = TaskRewardAdmin {
        id: object::new(ctx),
        user_profiles: table::new(ctx),
    };
    
    // Claim Publisher using OTW pattern
    let publisher = package::claim(otw, ctx);
    
    // Set up Display for Task
    let mut keys = vector::empty();
    let mut values = vector::empty();
    
    vector::push_back(&mut keys, string::utf8(b"name"));
    vector::push_back(&mut values, string::utf8(b"Task"));
    
    vector::push_back(&mut keys, string::utf8(b"description"));
    vector::push_back(&mut values, string::utf8(b"A task in the reward system"));
    
    let display = display::new_with_fields<Task>(
        &publisher,
        keys,
        values,
        ctx,
    );
    
    // Transfer Publisher and Display to deployer
    transfer::public_transfer(publisher, tx_context::sender(ctx));
    transfer::public_transfer(display, tx_context::sender(ctx));
    
    // Share the admin object
    transfer::share_object(admin);
}

// ============================================================================
// User Profile Functions
// ============================================================================

/// Get or create a user profile
fun get_or_create_profile(admin: &mut TaskRewardAdmin, user: address, _ctx: &TxContext): &mut UserProfile {
    if (!table::contains(&admin.user_profiles, user)) {
        let profile = UserProfile {
            total_tasks_completed: 0,
            total_points_earned: 0,
            level: 1,
        };
        table::add(&mut admin.user_profiles, user, profile);
    };
    table::borrow_mut(&mut admin.user_profiles, user)
}

/// Get user profile (read-only)
fun get_profile(admin: &TaskRewardAdmin, user: address): &UserProfile {
    assert!(table::contains(&admin.user_profiles, user), ETaskNotFound);
    table::borrow(&admin.user_profiles, user)
}

/// Calculate level based on total points
fun calculate_level(points: u64): u8 {
    let level = (points / POINTS_PER_LEVEL) + 1;
    if (level > 255) {
        255 // Max u8 value
    } else {
        (level as u8)
    }
}

/// Check and perform level up if needed
fun check_level_up(profile: &mut UserProfile): bool {
    let new_level = calculate_level(profile.total_points_earned);
    if (new_level > profile.level) {
        profile.level = new_level;
        true
    } else {
        false
    }
}

// ============================================================================
// Core Functions
// ============================================================================

/// Create a new task with reward points
public entry fun create_task(
    _admin: &mut TaskRewardAdmin,
    title: vector<u8>,
    description: vector<u8>,
    reward_points: u64,
    ctx: &mut TxContext
) {
    let creator = tx_context::sender(ctx);
    
    let task = Task {
        id: object::new(ctx),
        title: string::utf8(title),
        description: string::utf8(description),
        reward_points,
        status: status_pending(),
        creator,
        assignee: option::none(),
    };
    
    let task_id = object::id(&task);
    
    // Emit event
    event::emit(TaskCreated {
        task_id,
        creator,
        title: string::utf8(title),
        reward_points,
    });
    
    // Transfer task to creator
    transfer::public_transfer(task, creator);
}

/// Assign a task to a user
public entry fun assign_task(
    admin: &mut TaskRewardAdmin,
    task: &mut Task,
    assignee: address,
    ctx: &TxContext
) {
    let sender = tx_context::sender(ctx);
    
    // Only creator can assign tasks
    assert!(task.creator == sender, EUnauthorized);
    
    // Task must not be completed
    assert!(is_pending(&task.status), ETaskAlreadyCompleted);
    
    // Task must not already be assigned
    assert!(option::is_none(&task.assignee), ETaskAlreadyAssigned);
    
    // Assignee cannot be the creator
    assert!(assignee != task.creator, EInvalidAssignee);
    
    // Get or create assignee profile
    get_or_create_profile(admin, assignee, ctx);
    
    // Assign the task
    option::fill(&mut task.assignee, assignee);
    
    // Emit event
    event::emit(TaskAssigned {
        task_id: object::id(task),
        assignee,
        creator: task.creator,
    });
}

/// Mark a task as complete and award points to the user
public entry fun complete_task(
    admin: &mut TaskRewardAdmin,
    task: &mut Task,
    ctx: &mut TxContext
) {
    let sender = tx_context::sender(ctx);
    
    // Task must be pending
    assert!(is_pending(&task.status), ETaskAlreadyCompleted);
    
    // Task must be assigned
    assert!(option::is_some(&task.assignee), ETaskNotAssigned);
    
    // Only assignee can complete the task
    let assignee = *option::borrow(&task.assignee);
    assert!(assignee == sender, EUnauthorized);
    
    // Mark task as completed
    task.status = status_completed();
    
    // Get or create user profile
    let profile = get_or_create_profile(admin, assignee, ctx);
    
    // Award points
    profile.total_points_earned = profile.total_points_earned + task.reward_points;
    profile.total_tasks_completed = profile.total_tasks_completed + 1;
    
    // Check for level up
    let leveled_up = check_level_up(profile);
    let new_level = profile.level;
    
    // Emit events
    event::emit(TaskCompleted {
        task_id: object::id(task),
        assignee,
        reward_points: task.reward_points,
        new_level,
    });
    
    if (leveled_up) {
        event::emit(UserLeveledUp {
            user: assignee,
            old_level: new_level - 1,
            new_level,
            total_points: profile.total_points_earned,
        });
    };
}

/// Automatically level up user when they reach point thresholds
/// This is called automatically in complete_task, but can be called manually
public entry fun level_up(
    admin: &mut TaskRewardAdmin,
    ctx: &TxContext
) {
    let user = tx_context::sender(ctx);
    let profile = get_or_create_profile(admin, user, ctx);
    
    let old_level = profile.level;
    let leveled_up = check_level_up(profile);
    
    if (leveled_up) {
        event::emit(UserLeveledUp {
            user,
            old_level,
            new_level: profile.level,
            total_points: profile.total_points_earned,
        });
    };
}

// ============================================================================
// Getter Functions
// ============================================================================

/// Get task details
public fun get_task_title(task: &Task): String {
    task.title
}

/// Get task description
public fun get_task_description(task: &Task): String {
    task.description
}

/// Get task reward points
public fun get_task_reward_points(task: &Task): u64 {
    task.reward_points
}

/// Get task status
public fun get_task_status(task: &Task): u8 {
    task.status.value
}

/// Get task creator
public fun get_task_creator(task: &Task): address {
    task.creator
}

/// Get task assignee (returns 0x0 if not assigned)
public fun get_task_assignee(task: &Task): address {
    if (option::is_some(&task.assignee)) {
        *option::borrow(&task.assignee)
    } else {
        @0x0
    }
}

/// Check if task is pending
public fun is_task_pending(task: &Task): bool {
    is_pending(&task.status)
}

/// Check if task is completed
public fun is_task_completed(task: &Task): bool {
    is_completed(&task.status)
}

/// Check if task is assigned
public fun is_task_assigned(task: &Task): bool {
    option::is_some(&task.assignee)
}

/// Get user statistics
public fun get_user_stats(admin: &TaskRewardAdmin, user: address): (u64, u64, u8) {
    if (table::contains(&admin.user_profiles, user)) {
        let profile = table::borrow(&admin.user_profiles, user);
        (profile.total_tasks_completed, profile.total_points_earned, profile.level)
    } else {
        (0, 0, 1) // Default values for new users
    }
}

/// Get user's total tasks completed
public fun get_user_tasks_completed(admin: &TaskRewardAdmin, user: address): u64 {
    if (table::contains(&admin.user_profiles, user)) {
        table::borrow(&admin.user_profiles, user).total_tasks_completed
    } else {
        0
    }
}

/// Get user's total points earned
public fun get_user_points(admin: &TaskRewardAdmin, user: address): u64 {
    if (table::contains(&admin.user_profiles, user)) {
        table::borrow(&admin.user_profiles, user).total_points_earned
    } else {
        0
    }
}

/// Get user's level
public fun get_user_level(admin: &TaskRewardAdmin, user: address): u8 {
    if (table::contains(&admin.user_profiles, user)) {
        table::borrow(&admin.user_profiles, user).level
    } else {
        1
    }
}

// ============================================================================
// Leaderboard Functions
// ============================================================================

/// Get leaderboard data (returns top N users by points)
/// Note: This is a simplified version. For a full leaderboard, you'd need
/// to iterate through all users, which requires additional infrastructure.
public fun get_user_rank_info(admin: &TaskRewardAdmin, user: address): (u64, u64, u8) {
    get_user_stats(admin, user)
}
