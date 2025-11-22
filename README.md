# ⏰ Time Tracking for Remote Workers

A smart contract built on Stacks blockchain for tracking work hours and managing payments for remote workers.

## 🚀 Features

- ⏱️ **Clock In/Out System**: Workers can track their work sessions with timestamps
- 💼 **Project Management**: Organize work by projects and clients  
- 💰 **Automatic Earnings Calculation**: Based on hourly rates and time worked
- 👥 **Worker Management**: Add, deactivate, and manage remote workers
- 📊 **Work Session Tracking**: Detailed logs of all work sessions
- 💸 **Payment Processing**: Automated payment distribution to workers
- 🔒 **Access Control**: Owner-only administrative functions

## 📋 Contract Functions

### 👨‍💼 Admin Functions (Owner Only)

- `add-worker(worker-address, hourly-rate)` - Add a new worker
- `create-project(name, client)` - Create a new project
- `pay-worker(worker-id)` - Pay a worker their accumulated earnings
- `deactivate-worker(worker-id)` - Deactivate a worker
- `update-hourly-rate(worker-id, new-rate)` - Update worker's hourly rate
- `deactivate-project(project-id)` - Deactivate a project
- `deposit-funds()` - Add funds to contract for payments

### 👨‍💻 Worker Functions

- `clock-in(project-id)` - Start tracking time for a project
- `clock-out(description)` - Stop tracking time and log work description

### 🔍 Read-Only Functions

- `get-worker(worker-id)` - Get worker details
- `get-worker-by-address(address)` - Get worker by their address
- `get-project(project-id)` - Get project details
- `get-work-session(session-id)` - Get work session details
- `get-contract-balance()` - Get contract's STX balance

## 🛠️ Setup Instructions

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- Node.js and npm for testing

### Installation

1. Clone the repository:
```bash
git clone https://github.com/your-username/Time-Tracking-for-Remote-Workers
cd Time-Tracking-for-Remote-Workers
```

2. Check contract syntax:
```bash
clarinet check
```

3. Install test dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

## 📖 Usage Examples

### 1. 👨‍💼 Setting Up Workers and Projects

```clarity
;; Add a worker with $50/hour rate (in microSTX)
(contract-call? .time-tracking add-worker 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u50000000)

;; Create a project
(contract-call? .time-tracking create-project "Website Redesign" "Acme Corp")
```

### 2. ⏰ Worker Time Tracking

```clarity
;; Worker clocks in to project #1
(contract-call? .time-tracking clock-in u1)

;; Worker clocks out with description
(contract-call? .time-tracking clock-out "Completed homepage layout")
```

### 3. 💰 Payment Process

```clarity
;; Owner deposits funds
(contract-call? .time-tracking deposit-funds)

;; Owner pays worker #1
(contract-call? .time-tracking pay-worker u1)
```

## 📊 Data Structure

### Worker Data
- `worker-id`: Unique identifier
- `address`: Worker's Stacks address
- `hourly-rate`: Payment rate in microSTX
- `total-hours-worked`: Cumulative hours
- `total-earnings`: Unpaid earnings
- `is-active`: Worker status
- `current-session-start`: Active session block height
- `current-project-id`: Currently assigned project

### Project Data
- `project-id`: Unique identifier
- `name`: Project name (max 50 chars)
- `client`: Client name (max 50 chars)
- `is-active`: Project status
- `total-hours`: Total hours logged
- `created-at`: Creation block height

### Work Session Data
- `session-id`: Unique identifier
- `worker-id`: Associated worker
- `project-id`: Associated project
- `start-time`: Session start block
- `end-time`: Session end block
- `hours-worked`: Calculated work hours
- `amount-earned`: Payment for session
- `description`: Work description (max 200 chars)

## ⚠️ Important Notes

- ⏱️ Time calculation is based on block heights (1 hour ≈ 10 blocks)
- 💰 All monetary values are in microSTX (1 STX = 1,000,000 microSTX)
- 🔒 Only contract owner can perform administrative functions
- 👥 Workers can only clock in if they're active and not already clocked in
- 📝 Work sessions require a description when clocking out

## 🧪 Testing

Run the test suite to verify contract functionality:

```bash
npm test
```

The tests cover:
- ✅ Worker management
- ✅ Project creation
- ✅ Time tracking
- ✅ Payment processing
- ✅ Access control

---

Built with ❤️ for the remote work community using Stacks blockchain technology.
