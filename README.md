# 🎓 On-Chain Voucher Marketplace for School Fees

A decentralized marketplace where sponsors can purchase conditional vouchers that students can redeem for school fees, but only after their attendance is verified on-chain.

## 🌟 Features

- **Conditional Vouchers**: Sponsors create vouchers that are only redeemable after attendance verification
- **School Registration**: Educational institutions can register and verify student attendance  
- **Automated Payments**: Smart contract handles secure fund transfers upon successful redemption
- **Transparency**: All transactions and attendance records are immutable on the blockchain
- **Anti-Fraud**: Deterministic logic prevents voucher misuse and double-spending

## 🏗️ Smart Contract Functions

### 📝 School Registration
```clarity
(register-school "School Name")
```
Allows schools to register on the platform.

### 💰 Create Voucher
```clarity
(create-voucher student-principal school-principal amount duration-blocks)
```
Sponsors can create vouchers for specific students at registered schools.

### ✅ Verify Attendance  
```clarity
(verify-attendance student-principal school-principal)
```
Schools verify student attendance, enabling voucher redemption.

### 🎁 Redeem Voucher
```clarity
(redeem-voucher voucher-id)
```
Students redeem vouchers after attendance verification, transferring funds to schools.

## 🔍 Read-Only Functions

- `get-voucher(voucher-id)` - Get voucher details
- `get-school-info(school)` - Get school information  
- `get-attendance-status(student, school)` - Check attendance verification
- `get-sponsor-stats(sponsor)` - View sponsor statistics
- `get-contract-stats()` - Overall contract statistics
- `is-voucher-redeemable(voucher-id)` - Check if voucher can be redeemed

## 🚀 Usage Flow

1. **🏫 School Registration**: Schools register using `register-school`
2. **💳 Sponsor Creates Voucher**: Sponsor calls `create-voucher` with STX tokens
3. **🎯 Attendance Verification**: School verifies student attendance via `verify-attendance`  
4. **🏆 Student Redeems**: Student calls `redeem-voucher` to receive payment for school

## 💡 Example Scenario

1. Alice (sponsor) creates a 1000 STX voucher for Bob (student) at XYZ School
2. The voucher expires in 1000 blocks if not redeemed
3. XYZ School verifies Bob's attendance on-chain
4. Bob redeems the voucher, sending 1000 STX directly to XYZ School
5. All parties benefit: Alice supports education, Bob gets funded, School receives payment

## 🛡️ Security Features

- **Expiry Mechanism**: Vouchers expire after specified blocks
- **Authorization Checks**: Only authorized parties can perform specific actions
- **Attendance Verification**: Redemption requires verified attendance
- **Fund Escrow**: Contract securely holds funds until conditions are met

## 🎯 Impact

This system creates targeted education funding with built-in accountability, ensuring sponsors' contributions directly support verified student attendance while preventing fraud and misuse.
