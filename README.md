# Blockchain-based Public Transport Ticketing System

A decentralized ticketing system for public transportation built on the Stacks blockchain using Clarity smart contracts.

## Overview

This project implements a transparent, secure, and efficient ticketing system for public transport that leverages blockchain technology to:

- Eliminate ticket fraud and counterfeiting
- Provide real-time ticket validation
- Enable seamless multi-operator interoperability
- Maintain transparent transaction records
- Reduce operational costs through automation

## Features

### Core Functionality
- **Digital Ticket Purchase**: Users can buy tickets directly using STX tokens
- **Route Management**: Transport operators can manage routes, pricing, and schedules
- **Real-time Validation**: Instant ticket verification during travel
- **Multi-operator Support**: Single system supporting multiple transport companies
- **Transfer Management**: Handle ticket transfers between different routes/operators

### Smart Contracts
- **Transport Ticketing Contract**: Main contract handling ticket purchases, validation, and transfers
- **Route Management Contract**: Manages transport routes, operators, and pricing structures

## System Architecture

### Contracts Structure
```
contracts/
├── transport-ticketing.clar    # Main ticketing logic
└── route-management.clar       # Route and operator management
```

### Key Components
1. **Ticket Management**: Purchase, validate, and transfer tickets
2. **Route System**: Define routes with pricing and operator information
3. **Operator Registry**: Manage transport operators and their permissions
4. **Validation System**: Real-time ticket verification mechanism

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation
1. Clone the repository
2. Install dependencies: `npm install`
3. Run contract checks: `clarinet check`
4. Run tests: `npm test`

### Development
- Use `clarinet console` for interactive contract testing
- Deploy contracts using `clarinet integrate`
- Monitor contract events and transactions

## Usage

### For Passengers
1. Purchase tickets by calling the ticket purchase function with STX payment
2. Present digital ticket for validation during travel
3. Transfer tickets to other routes when needed

### For Transport Operators
1. Register as an operator in the system
2. Create and manage transport routes
3. Set pricing and schedules
4. Monitor ticket sales and validation data

### For System Administrators
1. Manage operator registrations
2. Oversee system operations
3. Handle dispute resolution

## Contract Functions

### Transport Ticketing
- `purchase-ticket`: Buy a ticket for a specific route
- `validate-ticket`: Validate ticket during travel
- `transfer-ticket`: Transfer ticket to different route
- `get-ticket-info`: Retrieve ticket details

### Route Management
- `register-operator`: Register new transport operator
- `create-route`: Create new transport route
- `update-pricing`: Modify route pricing
- `get-route-info`: Get route information

## Security Features

- **Immutable Records**: All transactions recorded on blockchain
- **Access Control**: Role-based permissions for operators and administrators
- **Fraud Prevention**: Cryptographic validation prevents ticket duplication
- **Transparent Pricing**: Public pricing information prevents overcharging

## Testing

Run the test suite to verify contract functionality:
```bash
npm test
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests to ensure functionality
5. Submit a pull request

## License

This project is open source and available under the MIT License.

## Support

For issues, questions, or contributions, please open an issue in the GitHub repository.