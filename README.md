# 🎖️ Reputation NFT System

A blockchain-based reputation system that mints NFT credentials for completed freelance jobs, building verifiable trust through decentralized job history.

## 🚀 Features

- 💼 **Job Management**: Create, complete, and confirm freelance jobs
- ⭐ **Rating System**: 5-star rating system with client feedback  
- 🏆 **NFT Credentials**: Mint reputation NFTs as proof of completed work
- 📊 **Statistics Tracking**: Comprehensive freelancer and client analytics
- 🎯 **Skill-based Reputation**: Category-specific reputation scores
- 🔒 **Trust Verification**: Dual confirmation system (client + freelancer)

## 📋 Contract Functions

### 🔧 Core Job Functions

#### `create-job`
```clarity
(create-job freelancer title description skill-category payment-amount)
```
Create a new job posting. Only clients can create jobs for freelancers.

#### `complete-job` 
```clarity
(complete-job job-id)
```
Mark a job as completed. Only the assigned freelancer can call this.

#### `confirm-completion`
```clarity
(confirm-completion job-id)
```
Confirm job completion and release payment. Only the client can call this.

#### `rate-job`
```clarity
(rate-job job-id rating feedback)
```
Rate completed work (1-5 stars) with optional feedback. Only clients can rate.

#### `mint-reputation-nft`
```clarity
(mint-reputation-nft job-id)
```
Mint an NFT credential for completed and rated work. Only freelancers can mint their own NFTs.

### 📊 Query Functions

#### `get-freelancer-stats`
```clarity
(get-freelancer-stats freelancer-principal)
```
Get comprehensive statistics for a freelancer including:
- Total jobs completed
- Total earnings
- Average rating
- Completed job count

#### `get-freelancer-reputation-score`
```clarity
(get-freelancer-reputation-score freelancer-principal)
```
Get the overall reputation score (average rating) for a freelancer.

#### `get-job`
```clarity
(get-job job-id)
```
Retrieve detailed information about a specific job.

#### `get-reputation-nft`
```clarity
(get-reputation-nft nft-id)
```
Get details of a minted reputation NFT including job info and rating.

## 🎯 Usage Example

### 1. Creating a Job
```clarity
;; Client creates a job for a freelancer
(contract-call? .reputation-nft-system create-job 
    'SP1234...FREELANCER 
    "Build React App" 
    "Create a responsive React application with TypeScript"
    "Web Development"
    u1000)
```

### 2. Completing Work
```clarity
;; Freelancer marks job as complete
(contract-call? .reputation-nft-system complete-job u1)

;; Client confirms completion
(contract-call? .reputation-nft-system confirm-completion u1)
```

### 3. Rating & NFT Minting
```clarity
;; Client rates the work
(contract-call? .reputation-nft-system rate-job u1 u5 "Excellent work!")

;; Freelancer mints reputation NFT
(contract-call? .reputation-nft-system mint-reputation-nft u1)
```

## 🏗️ Data Structures

### Job Record
- `client`: Principal who posted the job
- `freelancer`: Principal assigned to the job
- `title`: Job title (max 100 chars)
- `description`: Detailed description (max 500 chars)
- `skill-category`: Job category (max 50 chars)
- `payment-amount`: Payment in microSTX
- `status`: Current job status
- `created-at`: Block height when created
- `completed-at`: Block height when completed

### Reputation NFT
- `job-id`: Reference to completed job
- `freelancer`: NFT owner
- `skill-category`: Work category
- `rating`: Client rating (1-5)
- `payment-amount`: Job value
- `minted-at`: Mint block height
- `client`: Who provided the rating

## 🛡️ Security Features

- ✅ **Dual Confirmation**: Both parties must confirm job completion
- ✅ **Identity Verification**: Only authorized parties can perform actions
- ✅ **Anti-Fraud**: Prevents self-rating and fake jobs
- ✅ **Immutable Records**: All job history stored on blockchain
- ✅ **Rating Integrity**: One rating per job, cannot be changed

## 🚦 Job Workflow

```mermaid
graph TD
    A[Client Creates Job] --> B[Job Active]
    B --> C[Freelancer Completes]
    C --> D[Pending Confirmation]
    D --> E[Client Confirms]
    E --> F[Job Completed]
    F --> G[Client Rates Work]
    G --> H[Freelancer Mints NFT]
    H --> I[Reputation NFT Created]
```

## 🔗 Testing

Run the test suite:
```bash
npm install
npm test
```

## 📈 Reputation Scoring

The system calculates reputation through:
- **Overall Rating**: Average of all job ratings
- **Job Volume**: Total number of completed jobs  
- **Earnings**: Total amount earned across all jobs
- **Skill-Specific**: Category-based reputation scores
- **Client Satisfaction**: Feedback and repeat client rate

## 🏆 Benefits

### For Freelancers 💪
- Build verifiable reputation on blockchain
- Showcase skills with NFT credentials
- Transparent work history
- Portable reputation across platforms

### For Clients 🎯  
- Verify freelancer credibility
- Access to skill-specific ratings
- Transparent job completion history
- Reduced hiring risk

### For Platforms 🌐
- Decentralized trust infrastructure
- Reduced dispute resolution overhead
- Interoperable reputation system
- Community-driven quality control

## 📝 Contract Address

Deploy the contract and update this section with the deployed address.

---

*Built with ❤️ using Clarity and Stacks blockchain*
