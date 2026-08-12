import { LightningElement, track, wire, api } from 'lwc';
import insertLead from '@salesforce/apex/leadFormController.insertLead';
//import getAllProducts from '@salesforce/apex/leadFormController.getAllProducts';
import getAllPickListVal from '@salesforce/apex/leadFormController.getAllPickListValForAddress';
import getDependentStates from '@salesforce/apex/leadFormController.getDependentStates';
import getCampaignStatus from '@salesforce/apex/leadFormController.getCampaignStatus';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import thankyou from '@salesforce/resourceUrl/thankyou';

export default class QRBasedCampaignLeadForm extends LightningElement {
    @track leadRec = {};
    @track searchKey = '';
    @track allProducts = [];
    @track filteredProducts = [];
    @track selectedProducts = [];
    @track countryOptions = [];
    @track stateOptions = [];
    @track showMessage = false;
    @track title = '';
    @track message = '';
    @track variant = 'success';
    @track isActive = true;
    @track loading = true;
    @track showForm=true;
    _recordId;
    @api 
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
    }
    // @track recordId = ''
    ObjectByField = {
    Shipping_Address__CountryCode__s: 'Address__c'
    };
    thankyou=thankyou;
    connectedCallback(){
        debugger;
    
        console.log(' recordId: ', this.recordId);
        console.log('connectedCallback called123');
         this.checkStatus();
       
    }

    @api
    async checkStatus() {
        this.error = null;
        this.loading = true;
        this.status = null;
        console.log('in check status');
        try {
            const result = await getCampaignStatus({ campaignId: this.recordId });
           
            this.status = result;
             this.loading = false;

            if(this.status.message  == 'Campaign is active'){
                console.log('bfr get picklists');
                 this.getAllPicklistValues();
                 console.log('aftr get picklists');
            }else{
                this.isActive = false;
               
            }
        } catch (err) {
            console.error('Error in checkStatus:', err);
            this.error = this._extractError(err);
        } finally {
            this.loading = false;
        }
    }



    // getAllPicklistValues() {
    //     debugger;
    //     console.log('get picklists');
    //     getAllPickListVal({ ObjectByField : this.ObjectByField })
    //         .then(result => {
    //             const rawCountries = result['Shipping_Address__CountryCode__s'];
    //             if (Array.isArray(rawCountries)) {
    //                 this.countryOptions = rawCountries.map(item => ({
    //                     label: item.label,
    //                     value: item.value
    //                 }));
    //             }
    //             console.log('countryOptions ===> ' + JSON.stringify(this.countryOptions));
    //         })
    //         .catch(error => {
    //             console.error('Error loading picklist values:', error);
    //         });
    // }
    // mapToLabelValuePair(list) {
    //     return list.map(item => ({
    //         label: item,
    //         value: item
    //     }));
    // }
    // getDependantPicklists(selectedCountry) {
    //     debugger;
    //     getDependentStates({ objectName: 'Address__c', controllingField: 'Shipping_Address__CountryCode__s', dependentField: 'Shipping_Address__StateCode__s', selectedCountryCode: selectedCountry })
    //         .then(result => {
    //             this.stateOptions = result || [];
    //             // this.stateOptions = this.mapToLabelValuePair(this.stateOptions);//
    //             console.log('State Options:', JSON.stringify(this.stateOptions));
    //         })
    //         .catch(error => {
    //             console.error('Error fetching dependant picklists==>' + error);
    //         });
    // }
    // handleCountryChange(event){
    //     debugger;
    //     const name = event.target.name;
    //     const selectedValue = event.detail.value;
    //     console.log('Selected Value:', selectedValue);
    //     if(name === 'Country'){
    //         const selectedLabel = this.countryOptions.find(opt => opt.value === selectedValue)?.label;
    //         // this.leadRec.Country = selectedValue;
    //         this.leadRec.CountryCode = selectedValue;
    //         // this.leadRec.CountryValue = selectedValue;
    //         console.log('Selected Country Label:', selectedLabel);
    //         this.getDependantPicklists(selectedValue);
    //     }else if(name === 'State'){
    //         // this.leadRec.State = selectedValue;
    //         this.leadRec.StateCode = selectedValue;
    //         // this.leadRec.StatCode = UtilityClass.getCode(selectedValue, Address__c.Shipping_Address__StateCode__s);
            
    //         console.log('Selected State:', selectedValue);
    //     }
    //     event.target.setCustomValidity('');
    //     event.target.reportValidity();
    // }

    // @wire(getAllProducts)
    // wiredProducts({ data, error }) {
    //     if (data) {
    //         this.allProducts = data;
    //         this.filteredProducts = data;
    //     }
    // }
    // handleChange(event) {
    //     const field = event.target.type === 'checkbox' ? event.target.name : event.target.name;
    //     this.leadRec[field] = event.target.value;
    //     event.target.setCustomValidity('');
    //     event.target.reportValidity();
    // }

        handleChange(event) {
        const field = event.target.name;   // e.g., FirstName, LastName, Email
        const value = event.target.type === 'checkbox' ? event.target.checked : event.target.value;

        this.leadRec = { ...this.leadRec, [field]: value }; 

        event.target.setCustomValidity('');
        event.target.reportValidity();

        console.log('Updated leadRec:', JSON.stringify(this.leadRec));
    }

    // @track interestedProducts = [];
    // @track journeyRec = {};
            // saveLeadRecord(){
            // debugger;
            // this.leadRec = {...this.leadRec, LeadSource: 'QR Code'};
            // const isValid = this.validateRequiredFieldsByDataName('leadRec');
            // if(isValid){
            //     //this.interestedProducts = this.selectedProducts.map(prod => ({ Product__c: prod.Id }));
            //     // this.journeyRec = {...this.journeyRec, First_Name__c: this.leadRec.FirstName, Last_Name__c: this.leadRec.LastName, Email__c: this.leadRec.Email, Mobile__c: this.leadRec.Phone, Company__c: this.leadRec.Company,
            //     //     Status__c: 'New', Stage__c: 'New', Classification__c: 'FTC', Source__c: this.leadRec.LeadSource, Address__CountryCode__s: this.leadRec.Country, Address__StateCode__s: this.leadRec.State,
            //     //     Address__Street__s: this.leadRec.Street, Address__City__s: this.leadRec.City, Address__PostalCode__s: this.leadRec.PostalCode
            //     // };
            //     insertLead({ leadRec: this.leadRec,  campaignId: this.recordId })//interestedProducts: this.interestedProducts,journeyRec: this.journeyRec, 
            //         .then(() => {
            //             this.showToast('Success', 'Lead record created successfully!', 'success');
            //             this.leadRec = {};
            //         // this.selectedProducts = [];
            //         // this.searchKey = '';
            //         //  this.filteredProducts = [];
            //         })
            //         .catch(error => {
            //             console.error('Error inserting lead:', error);
            //             this.showToast('Error', 'Failed to create lead record.', 'error');
            //         });
            // }
            // }
    // handleInputChange1(event) {
    //     this.searchKey = event.target.value.toLowerCase();
    //     if (this.searchKey.length > 0) {
    //         this.filteredProducts = this.allProducts.filter(prod =>
    //             prod.Name.toLowerCase().includes(this.searchKey)
    //         );
    //     } else {
    //         this.filteredProducts = [];
    //     }
    // }
    // handleSelect(event) {
    //     debugger;
    //     const productId = event.currentTarget.dataset.id;
    //     const product = this.allProducts.find(p => p.Id === productId);
    //     if (!this.selectedProducts.find(p => p.Id === product.Id)) {
    //         this.selectedProducts = [...this.selectedProducts, product];
    //     }
    //     this.searchKey = '';
    //     this.filteredProducts = [];
    // }
    // removeProduct(event) {
    //     debugger;
    //     const productId = event.currentTarget.dataset.id;
    //     this.selectedProducts = this.selectedProducts.filter(p => p.Id !== productId);
    // }

    saveLeadRecord() {
        debugger
        console.log('Lead Record:', JSON.stringify(this.leadRec));
    this.leadRec = {...this.leadRec, LeadSource: 'QR Code',By_Pass_Validation_On_Campaign__c : true};
    if(!this.leadRec.Phone && !this.leadRec.Email){
        this.showToast('Error', 'Please provide at least Phone or Email.', 'error');
        return;
    }
    const isValid = this.validateRequiredFieldsByDataName('leadRec');
    // if(!this.leadRec.Street || !this.leadRec.City ||  !this.leadRec.StateCode || !this.leadRec.CountryCode){
    //     this.showToast('Error', 'Please provide Street, City, State, and Country.', 'error');
    //     return;
    // }
    this.leadRec.Campaign__c = this.recordId;
    if(isValid){
        debugger;
        this.loading=true;
        insertLead({ leadRec: this.leadRec, campaignId: this.recordId })
            .then(result => {
                this.showToast('Success', 'Lead record created successfully!', 'success');
                // this.loading=false;
                console.log('Inserted Lead:', result);
                this.leadRec = {};
                // this.leadRec.StateCode = '';
                // this.leadRec.CountryCode = '';
            })
            .catch(error => {
                console.log('leadRec-->', JSON.stringify(this.leadRec));
                console.error('Error inserting lead:', JSON.stringify(error));
                this.showToast('Error', 'Failed to create lead record.', 'error');
            });
                this.loading=false;
                this.showForm=false;
    }
    }

    validateRequiredFieldsByDataName(dataName) {
        const fields = this.template.querySelectorAll(`[data-name="${dataName}"]`);
        let allValid = true;
        let missingFields = [];

        fields.forEach((field) => {
            const value = field.value ? field.value.trim() : '';
            const isRequired = field.required;

            if (isRequired && !value) {
                allValid = false;
                const label = field.label || field.placeholder || field.name || 'Unnamed field';
                missingFields.push(label);
                field.setCustomValidity('This field is required.');
                field.reportValidity();
            } else {
                field.setCustomValidity('');
            }
        });

        if (!allValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Missing Required Fields',
                    message: 'Please fill out the following:\n' + missingFields.join(', '),
                    variant: 'error',
                    mode: 'sticky'
                })
            );
        }
        return allValid;
    }
showToast(title, message, variant) {
    this.title = title;
    this.message = message;
    this.variant = variant;
    this.showMessage = true;

    setTimeout(() => {
        this.showMessage = false;
    }, 3000);
}
get toastClass() {
    return this.variant === 'success' ? 'toast success-toast'
        : this.variant === 'error'   ? 'toast error-toast'
        : 'toast info-toast';
}

}