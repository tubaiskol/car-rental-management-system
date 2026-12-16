# Business Rules

These rules describe the conceptual model and the requirements to be enforced in the later database implementation. They do not imply that SQL enforcement has already been implemented.

| ID | Business rule |
| --- | --- |
| BR-01 | The customer named on a reservation is the designated driver of the resulting rental. |
| BR-02 | The reservation holder must have a driver's license valid on the actual pickup date. |
| BR-03 | Each vehicle belongs to exactly one category; a category can contain any number of vehicles. |
| BR-04 | Vehicle registration plates must be unique. |
| BR-05 | The return odometer reading cannot be lower than the pickup reading. |
| BR-06 | On completed return, the vehicle's current odometer reading is updated to the return reading. |
| BR-07 | Pricing plans for the same vehicle category must not overlap. |
| BR-08 | A reservation uses the category pricing plan valid on the planned pickup date, and retains the quoted daily rate. |
| BR-09 | Inspection fuel percentages must be in the range 0–100. |
| BR-10 | A fuel shortfall occurs when return fuel is lower than pickup fuel. |
| BR-11 | The actual refueling cost incurred to restore the pickup fuel level is added as a separate invoice line. |
| BR-12 | Consecutive non-cancelled reservations for a vehicle require at least 30 minutes between planned return and the next planned pickup. |
| BR-13 | Each customer can have at most one current driver's license record, which belongs to that customer. |
| BR-14 | Each reservation can result in at most one rental, and each rental originates from one reservation. |
| BR-15 | A rental can start only from a confirmed reservation. |
| BR-16 | Each rental starts with one pickup inspection and can be completed only after one return inspection is recorded. |
| BR-17 | A rental has exactly one pickup employee and at most one return employee. |
| BR-18 | A damage report and its linked maintenance record must refer to the same vehicle. |
| BR-19 | Reservations cannot overlap scheduled maintenance, and ongoing maintenance must be completed before handover. |
| BR-20 | Rental duration is rounded up to whole 24-hour periods, with a minimum of one day. Estimates use planned duration, and final charges use actual duration; both use the quoted daily rate. |
| BR-21 | An invoice line amount is billing quantity multiplied by unit price; the invoice total is the sum of line amounts. |
| BR-22 | Each reservation can have at most one payment; each payment belongs to exactly one reservation. |
| BR-23 | The payment amount must equal the final invoice total for the corresponding reservation. |
| BR-24 | Every payment belongs to exactly one subtype: CashPayment or CardPayment. |
| BR-25 | Employees cannot be assigned as their own supervisors. |
