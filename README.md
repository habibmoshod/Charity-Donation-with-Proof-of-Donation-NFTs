# 🎁 Charity Donation with Proof-of-Donation NFTs

A transparent charity donation platform built on Stacks that issues NFT certificates as proof of donations, ensuring accountability and recognition for donors.

## 🌟 Features

- 🏢 **Charity Registration**: Register verified charities on the platform
- 💝 **Secure Donations**: Donate STX directly to registered charities
- 🎨 **NFT Certificates**: Receive unique NFT proof-of-donation certificates
- 📊 **Donation Tracking**: Track all donations and donor statistics
- 🔍 **Transparency**: View charity information and donation history
- 👥 **Donor Recognition**: Build donor reputation with verifiable contribution history

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (optional, for testing)

### Installation

```bash
git clone <repository-url>
cd Charity-Donation-with-Proof-of-Donation-NFTs
clarinet integrate
```

## 📝 Usage

### 🏢 Register a Charity (Contract Owner Only)

```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts register-charity 
    "Red Cross Foundation" 
    "International humanitarian organization providing emergency assistance"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### 💖 Make a Donation

```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts donate 
    u1                           ; charity-id
    u1000000                     ; amount in microSTX (1 STX)
    (some "Keep up the great work!")) ; optional message
```

### 📊 Query Functions

#### Get Charity Information
```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts get-charity u1)
```

#### Get Donation Details
```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts get-donation u1)
```

#### Get Donor Statistics
```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts get-donor-stats 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

#### Get Contract Statistics
```clarity
(contract-call? .charity-donation-with-proof-of-donation-nfts get-contract-stats)
```

## 🏗️ Contract Structure

### 📋 Data Maps

- **charities**: Stores charity information and fundraising totals
- **donations**: Records all donation transactions with NFT references  
- **charity-donors**: Tracks donor relationships with specific charities
- **donor-stats**: Maintains overall donor statistics and reputation
- **token-uris**: Associates metadata URIs with NFT tokens

### 🎯 Core Functions

#### 🔧 Administrative
- `register-charity`: Add new verified charities (owner only)
- `update-charity-status`: Enable/disable charity fundraising (owner only)

#### 💰 Donation Flow
- `donate`: Process donations and mint proof-of-donation NFTs
- `transfer`: Transfer NFT ownership between users

#### 📖 Read Functions
- `get-charity`: Retrieve charity details and statistics
- `get-donation`: Get donation transaction details
- `get-donor-stats`: View donor contribution history
- `get-charity-donor-stats`: Check donor's relationship with specific charity

## 🎨 NFT Features

Each donation generates a unique SIP009-compliant NFT that serves as:

- 🏆 **Proof of Donation**: Cryptographic evidence of charitable contribution
- 📜 **Donation Certificate**: Permanent record with amount, charity, and timestamp
- 🎁 **Transferable Asset**: Can be gifted or traded while preserving donation history
- 🔗 **Metadata Link**: Contains donation details and charity information

## 🧪 Testing

Run the test suite:

```bash
clarinet test
```

Deploy to local testnet:

```bash
clarinet integrate
```

## 🔐 Security Features

- ✅ **Owner Controls**: Only contract owner can register charities
- 🛡️ **Input Validation**: Prevents invalid donations and duplicate entries  
- 💸 **Direct Transfers**: STX goes directly to charity wallets
- 📝 **Immutable Records**: All donations permanently recorded on blockchain
- 🔍 **Public Transparency**: All data publicly queryable

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🙏 Acknowledgments

- Built on [Stacks](https://www.stacks.co/) blockchain
- Uses [Clarity](https://clarity-lang.org/) smart contract language
- Implements [SIP009](https://github.com/stacksgov/sips/blob/main/sips/sip-009/sip-009-nft-standard.md) NFT standard
