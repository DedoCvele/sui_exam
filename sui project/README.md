# Task Management & Reward System

A Sui Move smart contract for managing tasks with a reward and leveling system. Users can create tasks, assign them to others, complete them, and earn points that level them up.

## Project Description

This project implements a decentralized task management system on the Sui blockchain where:
- Users can create tasks with reward points
- Tasks can be assigned to specific users or left open
- Users earn points when they complete assigned tasks
- Users automatically level up based on their total points earned
- All task operations emit events for tracking

## Features

### Core Functionality
- **Task Creation**: Create tasks with title, description, and reward points
- **Task Assignment**: Assign tasks to specific users (only creator can assign)
- **Task Completion**: Mark tasks as complete and earn reward points
- **Level System**: Automatic leveling based on points (100 points per level)
- **User Profiles**: Track total tasks completed, points earned, and current level

### Technical Features
- ✅ Custom error handling (7 error types)
- ✅ Event emission for all major operations (4 event types)
- ✅ One Time Witness (OTW) pattern for secure initialization
- ✅ Display objects for better UX
- ✅ Comprehensive getter functions
- ✅ Extensive test coverage (12+ tests)

## Project Structure

```
sui project/
├── Move.toml              # Move package configuration
├── sources/
│   ├── task_reward.move   # Main module with all functionality
│   └── task_reward_tests.move  # Comprehensive test suite
└── README.md              # This file
```

## Building and Testing

### Prerequisites
- Sui CLI installed and configured
- Sui testnet or devnet access (for deployment)

### Build the Project
```bash
sui move build
```

### Run Tests
```bash
sui move test
```

All tests should pass. The test suite includes:
- Happy path tests (task creation, assignment, completion, leveling)
- Failure case tests (unauthorized access, invalid operations)
- Getter function tests
- User statistics tests

## Deployment

### Deploy to Sui Testnet/Devnet

1. **Build for deployment:**
   ```bash
   sui move build
   ```

2. **Publish the package:**
   ```bash
   sui client publish --gas-budget 100000000
   ```

3. **After deployment, you'll receive:**
   - Package ID
   - TaskRewardAdmin shared object ID
   - Publisher object ID

4. **Set up Display (optional but recommended):**
   The Display object is automatically created during initialization. You can update it using:
   ```bash
   sui client call --package <PACKAGE_ID> \
     --module task_reward \
     --function update_display \
     --args <TASK_OBJECT_ID> \
     --gas-budget 10000000
   ```

## Function Descriptions

### Core Functions

#### `create_task`
Creates a new task with specified title, description, and reward points.

**Parameters:**
- `admin: &mut TaskRewardAdmin` - Shared admin object
- `title: vector<u8>` - Task title
- `description: vector<u8>` - Task description
- `reward_points: u64` - Points awarded on completion
- `ctx: &mut TxContext` - Transaction context

**Events:** Emits `TaskCreated`

**Example:**
```bash
sui client call --package <PACKAGE_ID> \
  --module task_reward \
  --function create_task \
  --args <ADMIN_OBJECT_ID> "My Task" "Task description" 100 \
  --gas-budget 10000000
```

#### `assign_task`
Assigns a task to a specific user. Only the task creator can assign.

**Parameters:**
- `admin: &mut TaskRewardAdmin` - Shared admin object
- `task: &mut Task` - The task to assign
- `assignee: address` - Address of user to assign to
- `ctx: &TxContext` - Transaction context

**Events:** Emits `TaskAssigned`

**Example:**
```bash
sui client call --package <PACKAGE_ID> \
  --module task_reward \
  --function assign_task \
  --args <ADMIN_OBJECT_ID> <TASK_OBJECT_ID> <ASSIGNEE_ADDRESS> \
  --gas-budget 10000000
```

#### `complete_task`
Marks a task as completed and awards points to the assignee.

**Parameters:**
- `admin: &mut TaskRewardAdmin` - Shared admin object
- `task: &mut Task` - The task to complete
- `ctx: &mut TxContext` - Transaction context

**Events:** Emits `TaskCompleted` and optionally `UserLeveledUp`

**Example:**
```bash
sui client call --package <PACKAGE_ID> \
  --module task_reward \
  --function complete_task \
  --args <ADMIN_OBJECT_ID> <TASK_OBJECT_ID> \
  --gas-budget 10000000
```

#### `level_up`
Manually trigger level up check (usually automatic on task completion).

**Parameters:**
- `admin: &mut TaskRewardAdmin` - Shared admin object
- `ctx: &TxContext` - Transaction context

**Events:** Emits `UserLeveledUp` if level increases

### Getter Functions

#### Task Getters
- `get_task_title(task: &Task): String` - Get task title
- `get_task_description(task: &Task): String` - Get task description
- `get_task_reward_points(task: &Task): u64` - Get reward points
- `get_task_status(task: &Task): u8` - Get status (0=Pending, 1=Completed)
- `get_task_creator(task: &Task): address` - Get creator address
- `get_task_assignee(task: &Task): address` - Get assignee (0x0 if unassigned)
- `is_task_pending(task: &Task): bool` - Check if pending
- `is_task_completed(task: &Task): bool` - Check if completed
- `is_task_assigned(task: &Task): bool` - Check if assigned

#### User Getters
- `get_user_stats(admin: &TaskRewardAdmin, user: address): (u64, u64, u8)` - Get all stats (tasks, points, level)
- `get_user_tasks_completed(admin: &TaskRewardAdmin, user: address): u64` - Get tasks completed
- `get_user_points(admin: &TaskRewardAdmin, user: address): u64` - Get total points
- `get_user_level(admin: &TaskRewardAdmin, user: address): u8` - Get current level

## Error Codes

The contract defines the following error codes:

- `ETaskNotFound (0)`: Task or user profile not found
- `ETaskAlreadyCompleted (1)`: Attempting to modify a completed task
- `ETaskNotAssigned (2)`: Attempting to complete an unassigned task
- `EUnauthorized (3)`: User doesn't have permission for this operation
- `ETaskAlreadyAssigned (4)`: Task is already assigned to someone
- `EInvalidAssignee (5)`: Invalid assignee (e.g., assigning to creator)
- `EInsufficientPoints (6)`: Reserved for future use

## Events

The contract emits the following events:

### TaskCreated
Emitted when a new task is created.
```move
struct TaskCreated {
    task_id: ID,
    creator: address,
    title: String,
    reward_points: u64,
}
```

### TaskAssigned
Emitted when a task is assigned to a user.
```move
struct TaskAssigned {
    task_id: ID,
    assignee: address,
    creator: address,
}
```

### TaskCompleted
Emitted when a task is completed.
```move
struct TaskCompleted {
    task_id: ID,
    assignee: address,
    reward_points: u64,
    new_level: u8,
}
```

### UserLeveledUp
Emitted when a user levels up.
```move
struct UserLeveledUp {
    user: address,
    old_level: u8,
    new_level: u8,
    total_points: u64,
}
```

## Level System

Users level up automatically based on their total points:
- **Level 1**: 0-99 points
- **Level 2**: 100-199 points
- **Level 3**: 200-299 points
- And so on...

Formula: `level = (total_points / 100) + 1`

## Usage Examples

### Complete Workflow

1. **Create a task:**
   ```bash
   sui client call --package <PACKAGE_ID> \
     --module task_reward \
     --function create_task \
     --args <ADMIN_ID> "Fix Bug" "Fix the login bug" 150 \
     --gas-budget 10000000
   ```

2. **Assign the task:**
   ```bash
   sui client call --package <PACKAGE_ID> \
     --module task_reward \
     --function assign_task \
     --args <ADMIN_ID> <TASK_ID> <ASSIGNEE_ADDRESS> \
     --gas-budget 10000000
   ```

3. **Complete the task (as assignee):**
   ```bash
   sui client call --package <PACKAGE_ID> \
     --module task_reward \
     --function complete_task \
     --args <ADMIN_ID> <TASK_ID> \
     --gas-budget 10000000
   ```

4. **Check user stats:**
   ```bash
   sui client call --package <PACKAGE_ID> \
     --module task_reward \
     --function get_user_stats \
     --args <ADMIN_ID> <USER_ADDRESS> \
     --gas-budget 10000000
   ```

## Wallet Integration

This contract works with any Sui-compatible wallet (Phantom, Sui Wallet, etc.). The wallet connection is handled on the frontend/client side:

1. Connect wallet using the wallet extension
2. Use the wallet's SDK to sign transactions
3. The contract receives the signer's address via `tx_context::sender(ctx)`

Example frontend integration (pseudo-code):
```javascript
// Connect wallet
const wallet = await connectWallet();

// Create task transaction
const tx = new Transaction();
tx.moveCall({
  target: `${PACKAGE_ID}::task_reward::create_task`,
  arguments: [adminId, "Task Title", "Description", 100]
});

// Sign and execute
await wallet.signAndExecuteTransaction({ transaction: tx });
```

## Code Quality

### Structure
- ✅ Well-organized code with clear sections (Errors, Constants, Events, Structs, Functions)
- ✅ Proper naming conventions
- ✅ No code duplication - helper functions used appropriately
- ✅ Proper use of Move abilities (key, store, drop, copy)

### Error Handling
- ✅ 7 custom error constants
- ✅ All assertions use custom error codes
- ✅ Descriptive error names

### Events
- ✅ 4 event types covering all major operations
- ✅ Events have copy and drop abilities
- ✅ Relevant data included in all events

### One Time Witness (OTW)
- ✅ OTW struct with drop ability
- ✅ Used in init() to claim Publisher
- ✅ Display objects set up for Task struct
- ✅ Publisher transferred to deployer

### Testing
- ✅ 12+ comprehensive tests
- ✅ Happy path coverage
- ✅ Failure case coverage with `#[expected_failure]`
- ✅ All validation logic tested
- ✅ Test helper functions with `#[test_only]`

## Future Enhancements

Potential improvements:
- Leaderboard functionality with top users
- Task categories and filtering
- Recurring tasks
- Task dependencies
- Reward token integration (SUI or custom tokens)
- Task expiration dates
- Priority levels

## License

This project is provided as-is for educational purposes.

## Contact

For questions or issues, please refer to the Sui documentation or community forums.
