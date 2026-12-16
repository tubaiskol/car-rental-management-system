# Conceptual ER Diagram

GitHub-compatible relationship overview of the 18-entity EER model. The [original course-specific Mermaid source](eer-diagram.mmd) retains detailed attributes, derived and multivalued attributes, weak entity identifiers, and EER specialization notation.

The payment specialization is total and disjoint: each payment is either a cash payment or a card payment, not both. RENTAL_INSPECTION and INVOICE_LINE are weak entities; RESERVATION_SERVICE is associative.

```mermaid
erDiagram
    CUSTOMER ||--o| DRIVER_LICENSE : "Has"
    CUSTOMER ||--o{ RESERVATION : "Makes"
    VEHICLE_CATEGORY ||--o{ VEHICLE : "Groups"
    VEHICLE_CATEGORY ||--o{ PRICING_PLAN : "Has Pricing Plans"
    VEHICLE ||--o{ RESERVATION : "Has Reservations"
    PRICING_PLAN ||--o{ RESERVATION : "Prices"
    RESERVATION ||--o| RENTAL : "Leads to a Rental"
    EMPLOYEE ||--o{ RENTAL : "Handles Pickup"
    EMPLOYEE |o--o{ RENTAL : "Handles Return"
    EMPLOYEE |o--o{ EMPLOYEE : "Supervises (Supervisor / Subordinate)"
    RENTAL ||--|{ RENTAL_INSPECTION : "Identifies"
    RESERVATION ||--o{ RESERVATION_SERVICE : "Includes"
    ADDITIONAL_SERVICE ||--o{ RESERVATION_SERVICE : "Appears in Service Selections"
    RENTAL ||--o{ DAMAGE_REPORT : "Has Damage Reports"
    VEHICLE ||--o{ VEHICLE_MAINTENANCE : "Has Maintenance Records"
    VEHICLE_MAINTENANCE |o--o{ DAMAGE_REPORT : "Handles Damage"
    RENTAL ||--o| INVOICE : "Has an Invoice"
    INVOICE ||--|{ INVOICE_LINE : "Identifies"
    RESERVATION ||--o| PAYMENT : "Has a Payment"
    PAYMENT ||--o| CASH_PAYMENT : "Payment subtype"
    PAYMENT ||--o| CARD_PAYMENT : "Payment subtype"
```
