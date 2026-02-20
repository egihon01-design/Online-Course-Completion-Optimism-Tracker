# Online Course Completion Optimism Tracker

A blockchain-based system built on Stacks that chronicles and tracks online course completion patterns, specifically designed to measure the gap between initial enthusiasm and actual course completion rates.

## Overview

The Online Course Completion Optimism Tracker is a smart contract system that provides transparent, immutable tracking of online learning behavior. It captures two critical metrics:

1. **Intro Video to Abandonment Duration**: Measures the typical dropout point after the initial burst of enthusiasm
2. **Certificate Fantasy vs Reality**: Compares imagined LinkedIn additions to actual course completions

This project brings accountability and humor to the universal experience of accumulating unfinished online courses, while providing valuable data insights into learning patterns.

## Problem Statement

Online course platforms have notoriously low completion rates (often below 10%). This system aims to:

- Track realistic completion metrics on the blockchain
- Create transparency around course engagement patterns
- Provide verifiable proof of completion attempts (not just completions)
- Gamify the learning process through on-chain accountability

## Smart Contracts

### 1. intro-video-to-abandonment-duration

Tracks and measures when users abandon courses after the initial introduction phase.

**Key Features:**
- Records course enrollment timestamp
- Tracks last activity timestamp
- Calculates abandonment duration
- Maintains dropout statistics
- Provides aggregate analytics on abandonment patterns

**Core Functions:**
- `enroll-in-course`: Register a new course enrollment
- `update-activity`: Update last activity timestamp
- `mark-abandoned`: Mark a course as abandoned
- `get-abandonment-stats`: Retrieve abandonment analytics

### 2. certificate-fantasy-vs-reality

Compares users' anticipated course completions with actual completion records.

**Key Features:**
- Records certificate expectations
- Tracks actual completions
- Calculates fantasy vs reality gap
- Maintains user achievement records
- Provides completion rate analytics

**Core Functions:**
- `set-certificate-expectation`: Declare intention to complete a course
- `complete-course`: Mark course as completed
- `get-reality-gap`: Calculate the gap between expectations and reality
- `get-completion-rate`: Get user's overall completion statistics

## Architecture

### Data Structure

Both contracts use similar data patterns:
- User-centric tracking with principal-based identification
- Course identification via unique string IDs
- Timestamp-based activity tracking
- Statistical aggregation for analytics

### Security Considerations

- Principal-based authorization ensures users can only modify their own data
- Read-only functions for public transparency
- Immutable historical records
- No admin privileges or centralized control

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

```bash
# Clone the repository
git clone https://github.com/egihon01-design/Online-Course-Completion-Optimism-Tracker.git

# Navigate to project directory
cd Online-Course-Completion-Optimism-Tracker

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Testing

```bash
# Run tests
npm test

# Run specific contract tests
clarinet test tests/intro-video-to-abandonment-duration_test.ts
clarinet test tests/certificate-fantasy-vs-reality_test.ts
```

### Deployment

```bash
# Deploy to testnet
clarinet deployments generate --testnet

# Deploy to mainnet
clarinet deployments generate --mainnet
```

## Usage Examples

### Enrolling in a Course

```clarity
(contract-call? .intro-video-to-abandonment-duration enroll-in-course "udemy-course-123")
```

### Setting Certificate Expectations

```clarity
(contract-call? .certificate-fantasy-vs-reality set-certificate-expectation "coursera-ml-2024" u30)
```

### Checking Your Reality Gap

```clarity
(contract-call? .certificate-fantasy-vs-reality get-reality-gap tx-sender)
```

## Use Cases

1. **Personal Accountability**: Track your own learning journey with immutable records
2. **Course Platform Analytics**: Understand real engagement patterns
3. **Gamification**: Create competitions around completion rates
4. **Educational Research**: Gather data on online learning behaviors
5. **NFT Achievements**: Mint proof-of-completion tokens

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

## Technical Stack

- **Language**: Clarity (Smart Contract Language for Stacks)
- **Development Framework**: Clarinet
- **Testing**: Vitest
- **Blockchain**: Stacks (Bitcoin-anchored blockchain)

## Project Structure

```
Online-Course-Completion-Optimism-Tracker/
├── contracts/
│   ├── intro-video-to-abandonment-duration.clar
│   └── certificate-fantasy-vs-reality.clar
├── tests/
│   ├── intro-video-to-abandonment-duration_test.ts
│   └── certificate-fantasy-vs-reality_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Roadmap

- [ ] Integration with major course platforms (Udemy, Coursera, Udacity)
- [ ] NFT badges for completion milestones
- [ ] Social features and leaderboards
- [ ] AI-powered dropout prediction
- [ ] Mobile app integration
- [ ] Multi-chain support

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Acknowledgments

- Inspired by the universal experience of abandoned online courses
- Built on the Stacks blockchain for Bitcoin-secured smart contracts
- Thanks to the Clarinet team for excellent development tools

## Contact

- GitHub: [@egihon01-design](https://github.com/egihon01-design)
- Project Link: [https://github.com/egihon01-design/Online-Course-Completion-Optimism-Tracker](https://github.com/egihon01-design/Online-Course-Completion-Optimism-Tracker)

---

*"The graveyard of unfinished courses is now immutably recorded on the blockchain."* 🎓⛓️
