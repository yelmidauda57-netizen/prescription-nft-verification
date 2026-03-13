
## Overview

This smart contract establishes a secure prescription verification system where each prescription is represented as a unique NFT. Healthcare providers can mint prescription tokens, pharmacies can verify authenticity, and patients can track their prescription history on-chain.

## Key Features

- **Unique Prescription Tokens**: Each prescription receives a distinct NFT identifier
- **Provider Authorization**: Only verified medical professionals can issue prescriptions
- **Pharmacy Verification**: Pharmacies can validate prescription authenticity before dispensing
- **Prescription Lifecycle**: Track prescription status from issuance to fulfillment
- **Patient Privacy**: Encrypted prescription data with secure access controls
- **Expiration Management**: Automatic validation of prescription validity periods
- **Audit Trail**: Complete on-chain history of prescription events
- **Refill Tracking**: Monitor remaining refills for controlled substances

## Contract Functionality

### Authorization Management
- Register and revoke healthcare provider credentials
- Manage pharmacy verification access
- Control administrative permissions

### Prescription Operations
- Mint new prescription NFTs with medical details
- Transfer prescriptions between authorized parties
- Mark prescriptions as filled or expired
- Query prescription status and metadata

### Verification System
- Validate prescription authenticity
- Check provider credentials
- Verify prescription expiration dates
- Track fulfillment history

## Technical Details

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Token Standard**: SIP-009 NFT
- **Data Storage**: On-chain metadata with optional off-chain references

## Usage

Healthcare providers issue prescriptions which are minted as NFTs. Patients receive the NFT representing their prescription. Pharmacies verify the NFT's authenticity and details before dispensing medication, then mark the prescription as fulfilled on-chain.

## Security Considerations

- Role-based access control for all sensitive operations
- Prescription data includes cryptographic hashes for tamper detection
- Time-locked validation prevents premature or expired prescription use
- Multi-signature support for high-risk medication prescriptions

## Testing

Run contract checks:
```bash
clarinet check
```

## License

This project is provided as-is for educational and development purposes.
