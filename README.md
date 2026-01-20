# Meeting-Coulda-Been-Email-Detector

Real-time analysis of calendar invites to quantify wasted life hours and improve meeting efficiency through smart contract validation.

## Overview

The Meeting-Coulda-Been-Email-Detector is a blockchain-based system built on the Stacks blockchain using Clarity smart contracts. This system analyzes meeting requests and provides automated validation to determine whether meetings are necessary or if they could be replaced with asynchronous communication.

## Problem Statement

Modern workplaces are plagued by unnecessary meetings that waste valuable time and resources. According to studies, professionals spend up to 23 hours per week in meetings, with many of these meetings being unproductive or unnecessary. This project aims to solve this problem by:

- Analyzing meeting agendas for substance and value
- Flagging meetings with low-value keywords and patterns
- Providing automated engagement tracking
- Quantifying time saved by avoiding unnecessary meetings

## System Architecture

The system consists of two primary smart contracts:

### 1. Agenda Substance Validator
This contract scans meeting invites and agendas for common time-wasting keywords and patterns. It maintains a database of flagged terms and calculates a "waste score" for each meeting.

**Key Features:**
- Keyword detection for terms like "sync", "touch base", "circle back"
- Scoring system for meeting quality
- Historical tracking of meeting patterns
- Admin controls for keyword management

### 2. Mute Button Engagement Faker
This contract tracks meeting engagement patterns and generates periodic acknowledgment signals to maintain the appearance of active participation while allowing users to focus on more productive work.

**Key Features:**
- Automated engagement signal generation
- Customizable response patterns
- Participation tracking
- Meeting duration monitoring

## Technical Details

### Built With
- **Blockchain**: Stacks
- **Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest

### Smart Contract Features
- Pure Clarity implementation (no cross-contract calls or traits)
- Error handling and validation
- Access control mechanisms
- Data persistence using maps and variables
- Read-only functions for querying state

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Basic understanding of Clarity and Stacks blockchain

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Meeting-Coulda-Been-Email-Detector
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

## Usage

### Deploying Contracts

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deploy
```

### Interacting with Contracts

**Validating a Meeting Agenda:**
```clarity
(contract-call? .agenda-substance-validator validate-meeting 
  "Daily sync to touch base and circle back on action items" 
  u60)
```

**Enabling Engagement Faker:**
```clarity
(contract-call? .mute-button-engagement-faker start-meeting 
  u60)
```

## Project Structure

```
Meeting-Coulda-Been-Email-Detector/
├── contracts/
│   ├── agenda-substance-validator.clar
│   └── mute-button-engagement-faker.clar
├── tests/
│   ├── agenda-substance-validator.test.ts
│   └── mute-button-engagement-faker.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Testing

The project includes comprehensive test suites for both contracts. Run tests using:

```bash
clarinet test
```

Or using npm:

```bash
npm test
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Security Considerations

- All contracts include proper error handling
- Access controls are implemented where necessary
- Input validation is performed on all public functions
- No external dependencies or trait usage

## Future Enhancements

- Integration with calendar APIs
- Machine learning-based meeting quality prediction
- Team-wide analytics dashboard
- Automated meeting rescheduling suggestions
- Integration with communication platforms

## License

This project is open source and available under the MIT License.

## Contact

For questions or suggestions, please open an issue in the repository.

## Acknowledgments

- Built with Clarinet by Hiro
- Inspired by the global movement to reduce meeting waste
- Thanks to the Stacks community for their support

---

**Remember**: Not every sync needs to be a meeting. Sometimes, an email is enough.
