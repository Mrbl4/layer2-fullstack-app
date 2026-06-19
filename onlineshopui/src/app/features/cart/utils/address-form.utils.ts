import { FormControl, FormGroup, Validators } from '@angular/forms';

export type AddressFormGroup = FormGroup<{
    country: FormControl<string>;
    city: FormControl<string>;
    county: FormControl<string>;
    streetAddress: FormControl<string>;
}>;

export function createAddressForm(): AddressFormGroup {
    return new FormGroup({
        country: new FormControl<string>('', {
            nonNullable: true,
            validators: [Validators.required]
        }),
        city: new FormControl<string>('', {
            nonNullable: true,
            validators: [Validators.required]
        }),
        county: new FormControl<string>('', {
            nonNullable: true,
            validators: [Validators.required]
        }),
        streetAddress: new FormControl<string>('', {
            nonNullable: true,
            validators: [Validators.required]
        })
    });
}
