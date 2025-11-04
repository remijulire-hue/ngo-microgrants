
A blockchain-based platform enabling transparent, instant disbursement of small grants to verified community projects. This system allows NGOs to efficiently allocate funds while maintaining full accountability and tracking.

## Overview

The NGO Microgrants Platform streamlines the process of distributing small-scale funding to grassroots initiatives. Organizations can create grant programs, evaluate proposals, and transfer funds instantly upon approval. Community projects submit proposals that get reviewed and, once verified, receive immediate funding without traditional banking delays.

## Core Features

### Grant Program Management
- NGOs establish funding pools with specific criteria
- Define maximum grant amounts and total available funding
- Set application periods and eligibility requirements
- Track disbursed funds and remaining budget

### Proposal Submission
- Communities submit detailed project proposals
- Include project description, funding amount, and timeline
- Attach verification documents and milestones
- Track proposal status in real-time

### Verification & Approval
- Multi-step review process for quality assurance
- Assigned reviewers evaluate proposals against criteria
- Transparent scoring and feedback mechanism
- Automated approval triggers instant disbursement

### Fund Disbursement
- Immediate transfer upon proposal approval
- No intermediary delays or processing fees
- Full transaction history on blockchain
- Automated tracking of grant lifecycle

### Reporting & Accountability
- Milestone tracking for funded projects
- Progress reports submitted by grant recipients
- Impact metrics and outcome documentation
- Public transparency for all transactions

## Technical Architecture

Built entirely in Clarity smart contract language for the Stacks blockchain, ensuring security and immutability. The contract handles all logic including program creation, proposal management, verification workflows, and fund transfers.

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
clarinet check
npm install
```

### Testing

```bash
clarinet test
```

## Usage

### For NGOs
1. Initialize a grant program with funding
2. Set evaluation criteria and maximum amounts
3. Review incoming proposals
4. Approve qualified projects for instant funding

### For Community Projects
1. Browse available grant programs
2. Submit proposal with required details
3. Respond to reviewer feedback
4. Receive funds immediately upon approval
5. Submit progress reports and milestones

## Security

All transactions are recorded immutably on the blockchain. Only authorized program administrators can approve disbursements, and all actions are fully auditable.

## License

MIT
