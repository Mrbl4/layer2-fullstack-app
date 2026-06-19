# Plan: Add Delivery Address to Order Creation Flow

## Context

Orders are created without delivery addresses. The database schema (`orders` table) already has `country`, `city`, `county`, `street_address` columns, and the `Order` entity has an `@Embedded Address address` field — but the order creation flow never collects or persists this data. The columns are always NULL.

**Goal:** Add an address form to the cart UI, send the address to the backend on order creation, map it into the entity, and add validation so orders cannot be placed without an address.

---

## Root Cause Analysis

This is an **incomplete feature** — the address infrastructure was designed from day one but the input pipeline was never connected. Here's the evidence:

### What was built (schema/entity/response layer):
- **DB migration V1** creates `orders` with `country`, `city`, `county`, `street_address` columns
- **`Order.java`** has `@Embedded private Address address`
- **`Address.java`** is a proper `@Embeddable` value object
- **`OrderResponseDto`** includes `AddressDto address`
- **`OrderMapper.toDto()`** maps the address to the response
- **`AddressMapper`** exists with a `toDto()` method
- **`AddressDto`** exists
- **Mock seed data** (`V1.1__populate_mock_data.sql`) inserts orders WITH addresses
- **Order detail page template** (line 43-50) renders `order()!.address.streetAddress` directly — it assumes non-null

### What was never built (input/request layer):
- **`OrderRequestDto`** — only has `List<OrderItemRequestDto> items`, no address
- **`OrderMapper.toEntity()`** — builds the Order without setting address (null)
- **`AddressMapper`** — has `toDto()` but no `toEntity()` reverse method
- **Frontend `CreateOrderDto`** — only has `items`, no address
- **Cart UI** — no address form anywhere
- **`OrderService.createOrder()`** — no logic to populate address from any source
- **`User` entity** — has no address field (so it wasn't meant to auto-fill from profile)

### The two workarounds masking the gap:
1. **Backend `OrderMapper.toDto()` line 32:** `order.getAddress() != null ? addressMapper.toDto(order.getAddress()) : null` — tolerates null instead of failing
2. **MSW mock handler (`orders-handler.mock.ts`):** hardcodes `{ country: 'USA', city: 'Seattle', county: 'King', streetAddress: '123 Pine Street' }` so the frontend mock mode looks correct

### The hidden crash bug:
The order detail page template (`order-detail-page.component.html` line 45) renders `order()!.address.streetAddress` without a null guard. When running against the real API, viewing any order's detail page will throw a `TypeError: Cannot read properties of null` because the address is always null. This only works in mock mode because of the hardcoded address.

### Why it was never connected:
The git history shows a single initial commit (`9e51a79 feat: added project for public internal use`). The entire codebase was committed at once. The address was part of the schema design but the input flow (DTO → mapper → controller) was simply never implemented. The `Location` entity (warehouses) also uses `@Embedded Address` — the schema was designed for a two-part fulfillment model (ship FROM location, ship TO customer address) but only the "ship from" side was completed via the strategy pattern.

---

## Phase 1: Backend Changes

### 1.1 Add `spring-boot-starter-validation` to `pom.xml`

The project has no validation dependency — `@Valid`/`@NotBlank` annotations won't work without it.

**File:** `onlineshopapi/pom.xml`
- Add `spring-boot-starter-validation` dependency

### 1.2 Add validation annotations to `AddressDto`

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/dto/AddressDto.java`
- Add `@NotBlank` on all four fields (country, city, county, streetAddress)

### 1.3 Add `address` field to `OrderRequestDto`

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/dto/OrderRequestDto.java`
- Add `@NotNull @Valid private AddressDto address;`

### 1.4 Add `toEntity()` to `AddressMapper`

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/dto/mapper/AddressMapper.java`
- Add reverse mapping method: `AddressDto` → `Address` entity (currently only `toDto` exists)

### 1.5 Update `OrderMapper.toEntity()` to map address

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/dto/mapper/OrderMapper.java` (line 45)
- Add `.address(addressMapper.toEntity(dto.getAddress()))` to the builder

### 1.6 Add `@Valid` to controller endpoint

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/controller/OrderController.java`
- Add `@Valid` before `@RequestBody OrderRequestDto dto`

### 1.7 Handle `MethodArgumentNotValidException` in `GlobalExceptionHandler`

**File:** `onlineshopapi/src/main/java/msg/onlineshopapi/exception/GlobalExceptionHandler.java`
- Add handler method returning 400 with field error details

### 1.8 Keep null guard in `OrderMapper.toDto()` (legacy data)

Pre-existing orders in the DB have NULL addresses. The null check on line 32 stays but is now understood as legacy support, not a workaround for missing input.

---

## Phase 2: Frontend Changes

### 2.1 Update `CreateOrderDto` type

**File:** `onlineshopui/src/app/core/types/dtos/order.dto.ts`
- Add `address: AddressDto` to `CreateOrderDto`

### 2.2 Create address form utility (new file)

**File:** `onlineshopui/src/app/features/cart/utils/address-form.utils.ts`
- Export `AddressFormGroup` type and `createAddressForm()` factory
- Uses `FormGroup` with `FormControl<string>` for each field, all with `Validators.required`
- Pattern matches existing form utilities in the project (e.g., register form)

### 2.3 Update `toCreateOrderDto` utility

**File:** `onlineshopui/src/app/features/cart/utils/cart.utils.ts`
- Change signature to `toCreateOrderDto(items: CartItem[], address: AddressDto): CreateOrderDto | null`
- Add `address` to the returned object

### 2.4 Update `CartSummaryComponent` — add disabled input

**File:** `onlineshopui/src/app/features/cart/components/views/cart-summary/cart-summary.component.ts`
- Add `isCheckoutDisabled = input<boolean>(false);`

**File:** `onlineshopui/src/app/features/cart/components/views/cart-summary/cart-summary.component.html`
- Change `[disabled]="isSubmitting()"` on Place Order button to `[disabled]="isSubmitting() || isCheckoutDisabled()"`

### 2.5 Update `CartOverviewPageComponent` (TypeScript)

**File:** `onlineshopui/src/app/features/cart/components/pages/cart-overview-page/cart-overview-page.component.ts`
- Add `ReactiveFormsModule` and `ErrorMessageComponent` to imports
- Create `addressForm` using `createAddressForm()`
- Update `onCheckout()`: validate form, extract `addressForm.getRawValue()`, pass to `toCreateOrderDto(items, address)`

### 2.6 Update cart overview page template

**File:** `onlineshopui/src/app/features/cart/components/pages/cart-overview-page/cart-overview-page.component.html`
- Add "Delivery Address" card below cart items list (inside the `lg:col-span-2` column)
- 4 input fields in a 2-column grid: Country, County, City, Street Address
- Each field uses `<app-error-message>` for validation feedback
- Pass `[isCheckoutDisabled]="addressForm.invalid"` to `<app-cart-summary>`
- Style matches existing form patterns (Tailwind classes from login/register pages)

### 2.7 Fix order detail page null guard

**File:** `onlineshopui/src/app/features/orders/components/pages/order-detail-page/order-detail-page.component.html`
- Lines 43-50 render `order()!.address.streetAddress` etc. without null safety
- Wrap the "Ship To" section in `@if (order()!.address)` to prevent crash on legacy orders that have null address
- This is needed because pre-fix orders in the DB will still have null addresses

### 2.8 Update MSW mock handler

**File:** `onlineshopui/src/app/core/mocks/interceptors/handlers/orders-handler.mock.ts`
- Use `body.address` from request instead of hardcoded address (keep hardcoded as fallback)

---

## Phase 3: Tests

### 3.1 Backend tests
- Update existing order creation tests to include address in request payload
- Add test for 400 response when address is missing

### 3.2 Frontend tests
- Update cart overview spec: fill address form before `onCheckout()` calls
- Add test: checkout does not proceed when address form is invalid

---

## Verification

1. **Backend:** `cd onlineshopapi && mvn test` — all tests pass
2. **Frontend:** `cd onlineshopui && npm test` — all tests pass
3. **Frontend lint:** `cd onlineshopui && npm run lint`
4. **Manual E2E:**
   - Start DB (`docker/development/docker-compose up -d`)
   - Start backend with local profile
   - Start frontend (`npm start`)
   - Log in as `john.doe@email.com` / `password`
   - Add products to cart, go to cart
   - Verify address form is visible, Place Order button disabled until form is valid
   - Fill address, place order — verify order appears in orders list with address data
   - Check DB: `SELECT country, city, county, street_address FROM orders ORDER BY created_at DESC LIMIT 1` — columns populated

---

## Feature Branch

Create branch: `feat/add-delivery-address-to-orders`
