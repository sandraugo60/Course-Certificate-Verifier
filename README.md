# Course Certificate Verifier Smart Contract

A comprehensive Clarity smart contract for issuing, verifying, and managing educational course completion certificates on the Stacks blockchain.

## Overview

This contract provides a decentralized certificate verification system where authorized educational institutions can issue tamper-proof certificates to students. All certificates are permanently recorded on the blockchain, ensuring authenticity and preventing fraud.

## Features

### Core Functionality
- **Certificate Issuance**: Authorized institutions can issue certificates with comprehensive metadata
- **Certificate Verification**: Anyone can verify certificate authenticity and validity
- **Certificate Revocation**: Issuers can revoke certificates with documented reasons
- **Verification Logging**: Track who verified certificates and when

### Access Control
- **Owner-Managed Authorization**: Contract owner controls which institutions can issue certificates
- **Role-Based Permissions**: Only authorized issuers can create certificates
- **Issuer Self-Management**: Issuers can only revoke their own certificates

### Data Management
- **Multi-Index Tracking**: Efficiently query certificates by student, course, or certificate ID
- **Batch Operations**: Verify multiple certificates in a single call
- **Statistics Tracking**: Monitor issuer activity and total certificates issued

## Contract Architecture

### Data Structures

**Certificate Record**
```clarity
{
  student: principal,
  issuer: principal,
  course-name: (string-ascii 100),
  course-id: (string-ascii 50),
  issue-date: uint,
  completion-date: uint,
  grade: (string-ascii 10),
  credits: uint,
  ipfs-hash: (string-ascii 100),
  is-revoked: bool,
  revocation-reason: (optional (string-ascii 200))
}
```

**Authorized Issuer**
```clarity
{
  institution-name: (string-ascii 100),
  is-active: bool,
  total-issued: uint,
  registered-at: uint
}
```

## Functions Reference

### Administrative Functions (Owner Only)

#### `register-issuer`
Register a new institution as an authorized certificate issuer.
```clarity
(register-issuer (issuer principal) (institution-name (string-ascii 100)))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-owner-only`, `err-invalid-input`, `err-already-exists`

#### `deactivate-issuer`
Suspend an issuer's ability to create new certificates.
```clarity
(deactivate-issuer (issuer principal))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-owner-only`, `err-not-found`

#### `reactivate-issuer`
Restore an issuer's certificate creation privileges.
```clarity
(reactivate-issuer (issuer principal))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-owner-only`, `err-not-found`

#### `set-platform-fee`
Update the platform fee (in microSTX).
```clarity
(set-platform-fee (new-fee uint))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-owner-only`

### Certificate Management Functions

#### `issue-certificate`
Create a new certificate for a student (authorized issuers only).
```clarity
(issue-certificate 
  (student principal)
  (course-name (string-ascii 100))
  (course-id (string-ascii 50))
  (completion-date uint)
  (grade (string-ascii 10))
  (credits uint)
  (ipfs-hash (string-ascii 100)))
```
- **Returns**: `(response uint uint)` - Returns the new certificate ID
- **Errors**: `err-unauthorized`, `err-invalid-input`, `err-invalid-date`
- **Validation**: Completion date cannot be in the future

#### `revoke-certificate`
Revoke a previously issued certificate (issuer only).
```clarity
(revoke-certificate (cert-id uint) (reason (string-ascii 200)))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-not-found`, `err-not-issuer`, `err-cert-revoked`

#### `log-verification`
Record that someone verified a certificate.
```clarity
(log-verification (cert-id uint))
```
- **Returns**: `(response bool uint)`
- **Errors**: `err-not-found`

### Read-Only Functions

#### `get-certificate`
Retrieve complete certificate details.
```clarity
(get-certificate (cert-id uint))
```
- **Returns**: `(response (optional certificate-data) never)`

#### `verify-certificate`
Check if a certificate is valid and get key details.
```clarity
(verify-certificate (cert-id uint))
```
- **Returns**: `(response verification-data uint)`
- **Returns**: `{ is-valid, student, issuer, course-name, issue-date, is-revoked }`

#### `get-issuer-info`
Get information about an authorized issuer.
```clarity
(get-issuer-info (issuer principal))
```

#### `get-student-cert-count`
Count total certificates issued to a student.
```clarity
(get-student-cert-count (student principal))
```

#### `get-student-certificate-at`
Get a specific certificate ID from a student's list.
```clarity
(get-student-certificate-at (student principal) (index uint))
```

#### `get-course-cert-count`
Count total certificates issued for a course.
```clarity
(get-course-cert-count (course-id (string-ascii 50)))
```

#### `batch-verify-certificates`
Verify multiple certificates in one call (max 10).
```clarity
(batch-verify-certificates (cert-ids (list 10 uint)))
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `err-owner-only` | Function restricted to contract owner |
| 101 | `err-not-found` | Certificate or issuer not found |
| 102 | `err-already-exists` | Issuer already registered |
| 103 | `err-unauthorized` | Caller not authorized to issue certificates |
| 104 | `err-invalid-input` | Invalid input parameters |
| 105 | `err-cert-revoked` | Certificate already revoked |
| 106 | `err-not-issuer` | Only the issuing institution can revoke |
| 107 | `err-invalid-date` | Completion date cannot be in future |

## Usage Example

### 1. Setup (Contract Owner)
```clarity
;; Register an educational institution
(contract-call? .cert-verifier register-issuer 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "Harvard University")
```

### 2. Issue Certificate (Authorized Issuer)
```clarity
(contract-call? .cert-verifier issue-certificate
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  "Advanced Blockchain Development"
  "CS-401"
  u840000  ;; completion block height
  "A+"
  u3  ;; 3 credits
  "QmX7Y8Z9...abc123")  ;; IPFS hash
```

### 3. Verify Certificate (Anyone)
```clarity
(contract-call? .cert-verifier verify-certificate u1)
;; Returns: (ok { is-valid: true, student: ST..., issuer: ST..., ... })
```

### 4. Revoke Certificate (Issuer)
```clarity
(contract-call? .cert-verifier revoke-certificate 
  u1 
  "Student violated academic integrity policy")
```

## Security Features

- **Immutable Records**: Certificates cannot be modified, only revoked
- **Authorization Checks**: All critical operations validate caller permissions
- **Input Validation**: Prevents empty strings and invalid dates
- **Revocation Protection**: Cannot revoke the same certificate twice
- **Role Separation**: Clear distinction between owner, issuers, and public

## Integration Guide

### IPFS Integration
Store certificate documents (PDFs, images) on IPFS and reference the hash in the contract:
```javascript
// Upload certificate PDF to IPFS
const hash = await ipfs.add(certificatePDF);
// Store hash in contract
await contract.issueCertificate(..., hash);
```

### Frontend Integration
```javascript
// Check if certificate is valid
const result = await contract.verifyCertificate(certId);
if (result.value.isValid && !result.value.isRevoked) {
  displayCertificate(result.value);
}
```

## Best Practices

1. **Always validate IPFS hashes** before issuing certificates
2. **Use descriptive course IDs** for easy tracking (e.g., "CS-101-2024-FALL")
3. **Document revocation reasons** thoroughly for transparency
4. **Regularly audit issuer activity** using `get-issuer-info`
5. **Batch verify certificates** when checking multiple credentials

## Future Enhancements

- Certificate transfer functionality
- Multi-signature authorization for revocations
- Certificate expiration dates
- Skill tags and competency mapping
- Integration with decentralized identity systems

