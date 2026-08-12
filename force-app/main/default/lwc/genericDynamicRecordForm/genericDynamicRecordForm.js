import { LightningElement, api, wire, track } from 'lwc';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import getPicklistValuesApex from '@salesforce/apex/UtilityClass.getPicklistValue';
import getRecordApex from '@salesforce/apex/UtilityClass.getRecord';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getCtsPersons from '@salesforce/apex/JourneySampleController.getCtsPersons';  
import getCaseCount from '@salesforce/apex/JourneySampleController.getCaseCount'; 

export default class GenericDynamicRecordForm extends LightningElement {
    @api objectApiName;
    @api recordId;
    @api parentId;
    @api formData;
    @api excludedKeywords;
    @api requireFields;
    @track fields = [];
    @track filteredFields = [];

     @track isCts = false;
    @track caseCountError = '';
    @track caseCtsPersons = [];
    @track isoppLookupField = false;
    

    @api 
    set casePersonOptions(value) {
        console.log('Child received value: ', JSON.stringify(value));
        this._casePersonOptions = value;
        this.caseCtsPersons = this._casePersonOptions;
    }
    get casePersonOptions() {
        return this._casePersonOptions;
    }

    

    @api
    validate() {
        debugger;
        let allValid = true;

        const inputs = this.template.querySelectorAll( 'lightning-input, lightning-combobox, lightning-dual-listbox, lightning-textarea' );
        inputs.forEach(input => {
            input.reportValidity();
            if (!input.checkValidity()) {
                allValid = false;
            }
        });

        const recordPickers = this.template.querySelectorAll('lightning-record-picker');
        recordPickers.forEach(picker => {
            if (!picker.value && picker.required) {
                allValid = false;
                picker.setCustomValidity('Please select a record.');
                picker.reportValidity();
            } else {
                picker.setCustomValidity('');
                picker.reportValidity();
            }
        });
            
        if (!allValid) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Please fill all required fields',
                variant: 'error'
            }));
        }

        return allValid;
    }


    @wire(getObjectInfo, { objectApiName: '$objectApiName' })
    objectInfo({ data, error }) {
        debugger;
        if (data) {
            console.log('casePersonOptions-->'+this.casePersonOptions);
            const fieldInfos = Object.values(data.fields);
            console.log('data ---> ' + JSON.stringify(fieldInfos));
            const fieldList = fieldInfos.map(field => {
                let fieldObj = {
                    apiName: field.apiName,
                    label: field.label,
                    dataType: field.dataType == 'Boolean' ? 'checkbox' 
                            : field.dataType == 'Currency' ? 'number' 
                            : field.dataType == 'Double' ? 'number' 
                            : field.dataType == 'String' ? 'text'
                            : field.dataType,
                    isStandard: ['String', 'Boolean', 'Integer', 'Double', 'Date', 'Datetime', 'Email', 'Phone', 'Url', 'Currency'].includes(field.dataType),
                    isRequired: this.requireFields.includes(field.apiName),
                    isTextArea: field.dataType === 'TextArea',
                    isPicklist: field.dataType === 'Picklist',
                    isMultipicklist: field.dataType === 'Multipicklist',
                    isLookup: field.dataType === 'Reference',
                    isAddress: field.compound && field.compoundComponentName === 'Address',
                    referenceTo: (field.referenceToInfos && field.referenceToInfos.length > 0)
                                ? field.referenceToInfos[0].apiName
                                : null,
                    picklistValues: [],
                    value: '',
                    multiValues: [],
                    address: { street: '', city: '', state: '', postalCode: '', country: '' }
                };
                console.log('fieldObj==>'+JSON.stringify(fieldObj));

                if (fieldObj.isAddress) {
                    fieldObj.streetName = field.apiName + '_Street';
                    fieldObj.cityName = field.apiName + '_City';
                    fieldObj.stateName = field.apiName + '_State';
                    fieldObj.postalCodeName = field.apiName + '_PostalCode';
                    fieldObj.countryName = field.apiName + '_Country';
                }
                if(fieldObj.apiName == 'CurrencyIsoCode'){
                    fieldObj.value = 'INR';
                }
                if(fieldObj.apiName == 'Opportunity__c'){
                    fieldObj.value = this.parentId;
                    this.isoppLookupField = true;
                }
                return fieldObj;
            });

            // this.fields = fieldList.filter(field => 
            //     !field.apiName.includes('Id') &&
            //     !field.apiName.includes('Created') &&
            //     !field.apiName.includes('Last') &&
            //     !field.apiName.includes('System') &&
            //     !field.apiName.includes('Deleted') &&
            //     !field.apiName.includes('Clone') &&
            //     !field.apiName.includes('Currency') &&
            //     !field.apiName.includes('GeocodeAccuracy') &&
            //     !field.apiName.includes('Owner') &&
            //     !field.apiName.includes('Contact__c')
            // );

            this.fields = fieldList.filter(field => 
                !this.excludedKeywords.some(keyword => field.apiName.includes(keyword))
            );

            

            this.filteredFields = this.fields.filter(f => !f.apiName.includes('Case'));



            const picklistPromises = this.filteredFields.map(field => {
                if (field.isPicklist || field.isMultipicklist) {
                    return getPicklistValuesApex({ objName: this.objectApiName, fieldName: field.apiName })
                        .then(result => {
                            field.picklistValues = Object.entries(result).map(([label, value]) => ({ label, value }));
                        });
                }
                return Promise.resolve();
            });

            Promise.all(picklistPromises).then(() => {
                // Now picklistValues are populated, safe to populate form data
                if(this.recordId) {
                    getRecordApex({ objectName: this.objectApiName, recordId: this.recordId })
                        .then(record => {
                            this.populateFormData(record);
                        });
                } else if(this.formData && Object.keys(this.formData).length > 0) {
                    this.populateFormData(this.formData);
                }
            });
        }
    }

    populateFormData(record) {
        debugger;
        this.filteredFields = this.filteredFields.map(field => {
            let value = record[field.apiName];
            if (field.isMultipicklist && value) {
                return { ...field, value: value, multiValues: value.split(';') };
            } else if (field.isLookup) {
                return { ...field, value: value ? value : '' };
            } else if (field.isAddress) {
                return {
                    ...field,
                    address: {
                        street: record[field.apiName + 'Street'] || '',
                        city: record[field.apiName + 'City'] || '',
                        state: record[field.apiName + 'State'] || '',
                        postalCode: record[field.apiName + 'PostalCode'] || '',
                        country: record[field.apiName + 'Country'] || ''
                    }
                };
            } else {
                return { ...field, value: value || '' };
            }
        });


        this.updateParent();
    }

    handleChange(event) {
        debugger;
        const { name, value } = event.target;
        this.filteredFields = this.filteredFields.map(field => field.apiName === name ? { ...field, value } : field);
        this.updateParent();
    }

    @track ctspersonId = null
    handleSampleDemoChange(event){
        debugger;
        const fieldName  = event.target.dataset.field;
        const value = event.target.value;  
        this[fieldName] = value;
        this.ctspersonId = value;
        this.updateParent();

    }

    handleMultiPicklistChange(event) {
        const { name, value } = event.target;
        this.filteredFields = this.filteredFields.map(field => 
            field.apiName === name ? { ...field, value: value.join(';'), multiValues: value } : field
        );
        this.updateParent();
    }

    handleLookupChange(event) {
        const fieldName = event.target.fieldName;
        const value = event.detail.recordId;
        this.filteredFields = this.filteredFields.map(field => 
            field.apiName === fieldName ? { ...field, value } : field
        );
        this.updateParent();
    }

    handleAddressChange(event) {
        const name = event.target.name;
        const [fieldApiName, addressPart] = name.split('_');
        this.filteredFields = this.filteredFields.map(field => {
            if(field.apiName === fieldApiName) {
                let addr = { ...field.address };
                addr[addressPart] = event.target.value;
                return { ...field, address: addr };
            }
            return field;
        });
        this.updateParent();
    }

    getCaseCount(caseOwnerId,sampleDate){
        debugger;
        getCaseCount({ caseOwnerId: caseOwnerId,samplereqDate:sampleDate })
        .then(result => {
            debugger;
            console.log('Case count for today:', result);
            this.caseCount = result; 
              if (result >= 2) {
                this.caseCountError = 'Already two cases are assigned to this user with the Sample required date. Selecting the same user will forward the case to the manager.';
              }else{
                this.caseCountError = '';
              }
        })
        .catch(error => {
            console.error('Error fetching case count:', error);
        });
    }

    

    updateParent() {
        debugger;
        const formData = {};
        this.filteredFields.forEach(field => {
            if (field.isAddress) {
                formData[field.apiName + 'Street'] = field.address.street;
                formData[field.apiName + 'City'] = field.address.city;
                formData[field.apiName + 'State'] = field.address.state;
                formData[field.apiName + 'PostalCode'] = field.address.postalCode;
                formData[field.apiName + 'Country'] = field.address.country;
            } else {
                formData[field.apiName] = field.value;
            }
        });
        formData['Case_no__c'] = this.ctspersonId;
        if (formData.Sample_Asignee__c === 'CTS') {
            this.isCts = true;
        } else {
            this.isCts = false;
        }
        if(formData.Case_no__c != null){
            this.getCaseCount(formData.Case_no__c,formData.Sample_Required_Date__c);
        }
        this.dispatchEvent(new CustomEvent('formchange', { detail: { formData } }));
    }
}