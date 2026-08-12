import { LightningElement, wire, track, api } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import getAccountAddresses from '@salesforce/apex/NavigateToNewOppController.getAccountAddresses';
import getProjectAddress from '@salesforce/apex/NavigateToNewOppController.getProjectAddress';
import getAllPickListValForAddress from '@salesforce/apex/NavigateToNewOppController.getAllPickListValForAddress';
import getFieldDependencies from '@salesforce/apex/NavigateToNewOppController.getFieldDependencies';
import getFieldCountryDependencies from '@salesforce/apex/NavigateToNewOppController.getFieldCountryDependencies';
import { createRecord } from 'lightning/uiRecordApi';
import OPPORTUNITY_OBJECT from '@salesforce/schema/Opportunity';
import getAllProjects from '@salesforce/apex/NavigateToNewOppController.getAllProjects';
import createOlis from '@salesforce/apex/NavigateToNewOppController.createOlis';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getPicklistValue from '@salesforce/apex/UtilityClass.getPicklistValue';
import { CurrentPageReference } from 'lightning/navigation';


export default class NavigateToNewOpp extends NavigationMixin(LightningElement) {
    @track wiredAccountsResult;
    
    @api recordId;
    @api visitId;
    // @track _visit;
    // @api get visit(){
    //     return this._visit;
    // }
    // set visit(value){
    //     debugger;
    //     this._visit = value;
    // }
    @track showAddNewAddress=false;
    @track billAddress;
    @track shipAddresses = [];
    @track compoundBillAddr;
    @track compoundShipAddr;
    @track accountId;
    @track convertedLead;
    // @track salesOppOfspecificationOpp;
    @track olis = [];

    @track isNextDisabled = true;
    @track noBillAddr = false;
    @track noShipAddr = false;
    @track selectedShipAddress;

    @track stateMap;
    @track stateMaps;
    @track countryMap;

    @track showProjects = true;
    @track selectedProjectId;
    @track accRec = {};

    projects = [];
    filteredProjects = [];
    @track searchText = '';
    @track selectedProjectName = '';
    @track isDropdownOpen=false;;

    get showDiscovery() {
        return this.accRec.RecordType.Name != 'Specifier';
    }
    wiredProjectResult;
    @track accRec = {};
    @track isSpecifier = false;
    @track projectShipAddrs = [];
    @track hasInitializedShipSelection = false;
    @wire(CurrentPageReference)
    getPageRef(pageRef) {
        if (!pageRef) {
            return;
        }

        const recordId =
            pageRef.state?.recordId ||
            pageRef.attributes?.recordId;

        if (recordId && recordId !== this.recordId) {
            this.recordId = recordId;
        }
    }
    @wire(getAllProjects , { accId: '$recordId' })
    wiredProjects(result) {
        debugger;
        this.wiredProjectResult = result; 
        const { data, error } = result;
        if (data) {
            this.projects = data.projectList || [];
            this.accRec = data.accRec || {};
            this.isSpecifier = this.accRec && this.accRec.Type == 'Specifier';
            this.searchText = this.accRec?.Project__r?.Name || '';
            this.selectedProjectId = this.accRec?.Project__c || null;
            this.isNextDisabled = this.searchText != null ? false : true;
            //c/acceptRejectSamplethis.filteredProjects = this.searchText ? this.projects.filter(proj => proj.Name.toLowerCase().includes(this.searchText)) : data.projectList;
            this.filteredProjects = data.projectList;
        } else if (error) {
            console.error(error);
        }
    }
    async getCountryDependentStates(){
        debugger;
        try{
            const result = await getFieldCountryDependencies({ objectName:'Opportunity', controllingField: 'Shipping_Address__CountryCode__s', dependentField: 'Shipping_Address__StateCode__s' })
            if(result){
                this.stateMaps = result;
            }
        }catch(error){
            console.error('Error while fetching the coutry state code');
        }
    }
    handleBlur(event){
        const selectedId = event.target.dataset.id;
        const selectedProject = this.projects.find(proj => proj.Id === selectedId);
        if (selectedProject) {
            this.selectedProjectName = selectedProject.Name;
            this.searchText = this.selectedProjectName;
            this.selectedProjectId=selectedProject.Id;
            if(this.selectedProjectId!=null){
                this.isNextDisabled = false;
            }
            this.isDropdownOpen = false; 
        }
    }
    handleInputClick() {
        debugger;
        this.isDropdownOpen = true;
        if (!this.searchText) {
            this.filteredProjects = this.projects;
        }
    }
    handleInputFocus(event) {
    this.isDropdownOpen = true;
}

    handleSearch(event) {
        debugger;
        this.searchText = event.target.value.toLowerCase();
        if (this.searchText) {
            this.filteredProjects = this.projects.filter(proj =>
                proj.Name.toLowerCase().includes(this.searchText)
            );
        } else {
            this.filteredProjects = this.projects;
        }
        this.isDropdownOpen = true;
    }

    handleSelectProjects(event) {
        debugger
        const selectedId = event.target.dataset.id;
        const selectedProject = this.projects.find(proj => proj.Id === selectedId);
        if (selectedProject) {
            this.selectedProjectName = selectedProject.Name;
            this.searchText = this.selectedProjectName;
            this.selectedProjectId=selectedProject.Id;
            if(this.selectedProjectId!=null){
                this.isNextDisabled = false;
            }
            this.isDropdownOpen = false; 
        }
    }
    showlooupConsDropdown(event){
        this.isDropdownOpen=!(this.isDropdownOpen);
    }
    connectedCallback() {
        debugger;
        this.getCountryDependentStates();
        window.addEventListener('click', this.handleOutsideClick.bind(this));
    }
    getStateLabel(country, code) {
        if (!country || !code || !this.stateMaps?.[country]) {
            return '';
        }
        const countryMap = this.stateMaps[country];

        // Case 1: code is already a valid state CODE → return its label
        const labelMatch = Object.keys(countryMap).find(key => countryMap[key] === code);
        if (labelMatch) {
            return labelMatch;
        }

        // Case 2: code is actually already a LABEL → just return it as-is
        if (Object.prototype.hasOwnProperty.call(countryMap, code)) {
            return code;
        }

        return '';
    }
    getStateCode(country, label) {
        if (!country || !label) return label || '';
        // stateMaps may be keyed by country code (e.g. "IN") or label (e.g. "India") - try both
        const countryMap = this.stateMaps?.[country] || this.stateMaps?.[this.getCountryLabel(country, this.shippingCountryOptions)];
        if (!countryMap) return label;

        // countryMap is { label: code } based on getStateLabel's existing logic
        if (Object.prototype.hasOwnProperty.call(countryMap, label)) {
            return countryMap[label]; // label -> code
        }
        return label; // already a code, or no match found
    }

    disconnectedCallback() {
        debugger
        window.removeEventListener('click', this.handleOutsideClick.bind(this));
    }

    handleOutsideClick(event) {
        if(!this.isDropdownOpen){
        if (!this.template.contains(event.target)) {
            this.isDropdownOpen = false;
        }
    }
    }
    handleProjectChange(event) {
    console.log('Selected Project Id:', event.detail.projectId);
    console.log('Selected Project Name:', event.detail.projectName);
}

    @track showNewProjectScreen = false;
    createNewProject() {
        this.showNewProjectScreen = true;
    }
    // handleSuccessProject(event) {
    //     this.dispatchEvent(
    //         new ShowToastEvent({
    //             title: 'Success',
    //             message: 'Project record created successfully!',
    //             variant: 'success'
    //         })
    //     );
    //     refreshApex(this.wiredProjectResult);
    //     this.showNewProjectScreen = false; 
    // }
handleSuccessProject(event) {
    const newProjectId = event.detail.id;

    this.dispatchEvent(
        new ShowToastEvent({
            title: 'Success',
            message: 'Project record created successfully!',
            variant: 'success'
        })
    );

    refreshApex(this.wiredProjectResult).then(() => {
        // find new project in refreshed list
        const createdProject = this.projects.find(p => p.Id === newProjectId);

        if (createdProject) {
            this.searchText = createdProject.Name;            
            this.selectedProjectId = createdProject.Id;
            this.selectedProjectName = createdProject.Name;
            this.isNextDisabled = false;
        }

        this.filteredProjects = this.projects; // refresh dropdown list
        this.isDropdownOpen = true;
    });

    this.showNewProjectScreen = false;
}

    handleCancelProject() {
        this.showNewProjectScreen = false;
        
    }
    closeQuickAction2() {
        debugger;
        this.dispatchEvent(
            new CustomEvent('closeaction', {
                bubbles: true,
                composed: true
            })
        );
    }
    @wire(getAccountAddresses, { accountId: '$recordId' })
    wiredResults(result) {
        this.wiredAccountsResult = result;
        const { data, error } = result;
        if (data) {
            debugger;
            this.accountId = this.recordId;
            this.stateMap = data.stateMap;
            this.countryMap = data.countryMap;
            this.accRec = data.accRec;
            this.opportunityRecordTypeId = data.opportunityRecordTypeId;
            this.convertedLead = data.convertedLead;
            // this.salesOppOfspecificationOpp = data.salesOppOfspecificationOpp;
            this.olis = data.olis;

            if (data.billAddress) {
                this.compoundBillAddr = data.billAddress;
                const a = data.billAddress;
                this.billAddress = a ? [a.street, a.city, a.state, a.postalCode, a.country].filter(Boolean).join(', ') : '';
            } else {
                this.noBillAddr = true;
            }

            // if (data.shipAddresses && data.shipAddresses.length > 0) {
            //     this.compoundShipAddr = data.shipAddresses;
            //     this.shipAddresses = data.shipAddresses.map(sa => {
            //         const a = sa.address;
            //         const formatted = a ? [a.street, a.city, a.state, a.postalCode, a.country].filter(Boolean).join(', ') : '';
            //         return { Id: sa.Id, address: formatted, selected: false, source: 'Account' };
            //     });
            //             const uniqueMap = new Map();
            //             this.shipAddresses.forEach(addr => {
            //                 uniqueMap.set(addr.address, addr);
            //             });
            //             this.shipAddresses = Array.from(uniqueMap.values());
            //             this.shipAddresses=this.shipAddresses.reverse();
            //             this.shipAddresses=this.shipAddresses.map((item, index) => {
            //                 if(index==0){
            //                     return {
            //                         ...item,
            //                         selected: true
            //                     }
            //                 }
            //                 return {
            //                     ...item,
            //                     selected: false
            //                 }
            //             })
            // } else {
            //     this.noShipAddr = true;
            // }
            if (data.shipAddresses && data.shipAddresses.length > 0) {
                    this.compoundShipAddr = data.shipAddresses.map(sa => ({
                        ...sa,
                        source: sa.source || 'Account'   // guarantee source is always present
                    }));
                    this.rebuildShipAddresses();
                } else {
                    this.noShipAddr = true;
                    this.rebuildShipAddresses();
                }
        } else if (error) {
            console.error('Error loading addresses', error);
            this.noBillAddr = !this.billAddress;
            this.noShipAddr = !(this.shipAddresses && this.shipAddresses.length);
        }
    }
    rebuildShipAddresses() {
    const accountAddrs = this.compoundShipAddr || [];
    const combined = [...accountAddrs, ...this.projectShipAddrs];

    let mapped = combined.map(sa => {
        const a = sa.address;
        const formatted = a ? [a.street, a.city, a.state, a.postalCode, a.country].filter(Boolean).join(', ') : '';
        return { Id: sa.Id, address: formatted, selected: false, source: sa.source || 'Account' };
    });

    const uniqueMap = new Map();
    mapped.forEach(addr => uniqueMap.set(addr.address, addr));
    mapped = Array.from(uniqueMap.values());

    if (!this.hasInitializedShipSelection && mapped.length > 0) {
        mapped = mapped.map((item, index) => ({ ...item, selected: index === 0 }));
        const firstFull = combined.find(sa => sa.Id === mapped[0].Id);
        if (firstFull) {
            this.selectedShipAddress = firstFull;
            this.accShippAddsId = firstFull.Id;
            this.accShippAddsSource = firstFull.source || 'Account';
            this.isNextDisabled = !(this.compoundBillAddr && this.selectedShipAddress);
        }
        this.hasInitializedShipSelection = true;
    } else {
        mapped = mapped.map(item => ({
            ...item,
            selected: this.selectedShipAddress && item.Id === this.selectedShipAddress.Id
        }));
    }

    this.shipAddresses = mapped;
}
    handleSelect(event) {
        const selectedId = event.target.dataset.id;
        this.shipAddresses = this.shipAddresses.map(addr => ({ ...addr, selected: addr.Id === selectedId }));

        const combined = [...(this.compoundShipAddr || []), ...this.projectShipAddrs];
        const selected = combined.find(sa => sa.Id === selectedId);
        if (selected) {
            this.selectedShipAddress = selected;
            this.accShippAddsId = selected.Id;
            this.accShippAddsSource = selected.source || 'Account';
            if (this.compoundBillAddr) {
                this.isNextDisabled = false;
            }
        }
    }

    handleCancel() {
        debugger;
        this.dispatchEvent(new CustomEvent('closeopp')); 
        this.dispatchEvent(new CloseActionScreenEvent());
        this.closeQuickAction2();
    }
    handleBillingChange(event) {
        debugger;
        const addr = event.detail;
        this.billingStreet = addr.street;
        this.billingCity = addr.city;
        const countryVal = this.billingCountryOptions.find(opt => opt.label === addr.country)?.value || addr.country;
        if (this.billingCountryCode !== countryVal) {
            this.billingCountryCode = countryVal;
            this.getDependantPicklists(
                'Billing_Address__CountryCode__s',
                'Billing_Address__StateCode__s',
                'billing'
            );
        }
        this.billingStateCode = this.billingStateOptions.find(opt => opt.label === addr.province)?.value || addr.province;
    }
    get shippingAddressId(){
        if (this.accShippAddsSource === 'Account' && this.accShippAddsId && !this.accShippAddsId.startsWith('001')) {
            return this.accShippAddsId;
        }
        return null;
    }
    handleShippingChange(event) {
        debugger;
        const addr = event.detail;
        this.shippingStreet = addr.street;
        this.accShippAddsId = addr.Id;
        this.shippingCity = addr.city;
        this.shippingPostalCode = addr.postalCode;
        const countryVal = this.shippingCountryOptions.find(opt => opt.label === addr.country)?.value || addr.country;
        if (this.shippingCountryCode !== countryVal) {
            this.shippingCountryCode = countryVal;
            this.getDependantPicklists(
                'Shipping_Address__CountryCode__s',
                'Shipping_Address__StateCode__s',
                'shipping'
            );
        }
        // setTimeout(() => {
        // this.shippingStateCode = this.billingStateOptions.find(opt => opt.label === addr.province)?.value || addr.province;;
        // }, 100);
        // this.shippingStateCode = this.shippingStateOptions.find(opt => opt.label === addr.province)?.value || addr.province;
    }
    getDependantPicklists(controllingField, dependentField, type) {
        debugger;
        return getFieldDependencies({ objectName: 'Opportunity', controllingField: controllingField, dependentField: dependentField })
            .then(result => {
                let countryCode, countryLabel, targetOptions;

                if (type === 'billing') {
                    countryCode = this.billingCountryCode;
                    countryLabel = this.getCountryLabel(countryCode, this.billingCountryOptions);
                    targetOptions = countryLabel ? result[countryLabel] : [];
                    this.billingStateOptions = this.mapToLabelValuePair(targetOptions);

                    if (this.compoundBillAddr?.state) {
                        this.billingStateCode =
                            this.billingStateOptions.find(opt => opt.label === this.compoundBillAddr.state)?.value || '';
                    }
                } else if (type === 'shipping') {
                    countryCode = this.shippingCountryCode;
                    countryLabel = this.getCountryLabel(countryCode, this.shippingCountryOptions);
                    targetOptions = countryLabel ? result[countryLabel] : [];
                    this.shippingStateOptions = this.mapToLabelValuePair(targetOptions);

                    if (this.selectedShipAddress?.state) {
                        // this.shippingStateCode =
                        //     this.shippingStateOptions.find(opt => opt.label === this.selectedShipAddress.state)?.value || '';
                    }
                }
            })
            .catch(error => {
                console.error('Error fetching dependant picklists==>' + error);
            });
    }
    mapToLabelValuePair(values) {
        return values.map(value => ({
            label: value, value: value
        }));
    }
    getCountryLabel(code, options) {
        const match = options.find(opt => opt.value === code);
        return match ? match.label : null;
    }

    @track showOppForm = false;
    @track opportunityRecordTypeId;
    @track oppName;
    @track defaultCloseDate;
    @track divisionOptions = [];
    @track divisionCodeValue = '';

    @track isPicklistLoading = false;

    handleNext() {
        debugger;
        this.isPicklistLoading = true;
        this.getAllPicklistValues().finally(() => {
            this.isPicklistLoading = false;
        });
        this.showOppForm = true;
        const billing = this.compoundBillAddr || {};
        const shipping = this.selectedShipAddress || {};

        const closeDate = new Date();
        closeDate.setMonth(closeDate.getMonth() + 6);
        this.defaultCloseDate = closeDate.toISOString().slice(0, 10);
        this.oppName = (this.accRec?.Name || '') + '-';
        if (this.accRec?.Division_Code__c) {
            const codes = this.accRec.Division_Code__c.split(';').map(c => c.trim()).filter(Boolean);
            this.divisionOptions = codes.map(c => ({ label: c, value: c }));
            this.divisionCodeValue = codes.length === 1 ? codes[0] : '';
            // if (codes.length === 1) {
            //     this.divisionCodeValue = codes[0];
            // } else if (codes.length > 1) {
            //     this.divisionCodeValue = '';
            // }
        } else {
            this.divisionOptions = [];
            this.divisionCodeValue = '';
        }
    }

    handleDivisionChange(event) {
        debugger;
        this.divisionCodeValue = event.detail.value;
    }

    handleOppSuccess(event) {
        console.log('Opportunity created:', event.detail.id);
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    handleOppError(event) {
        console.error('Error creating Opportunity:', event.detail);
    }

    closeQuickAction() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }
    @track addressProject='';
    handleProjectsNext() {
    this.showProjects = false;
    getProjectAddress({ projectId: this.selectedProjectId })
        .then(projAddr => {
            this.noShipAddr = false;
            const structuredAddr = {
                street: projAddr.street || '',
                city: projAddr.city || '',
                state: projAddr.state || '',
                postalCode: projAddr.postalCode || '',
                country: projAddr.country || ''
            };
            this.addressProject = structuredAddr;

            const newProjAddr = {
                Id: projAddr.Id,
                address: structuredAddr,
                source: 'Project'
            };

            this.projectShipAddrs = [
                ...this.projectShipAddrs.filter(p => p.Id !== newProjAddr.Id),
                newProjAddr
            ];

            this.rebuildShipAddresses();

            this.shipAddresses = this.shipAddresses.map(addr => ({
                ...addr,
                selected: addr.Id === projAddr.Id
            }));
            this.selectedShipAddress = newProjAddr;
            this.accShippAddsId = newProjAddr.Id;
            this.accShippAddsSource = 'Project';
            this.isNextDisabled = false;
        })
        .catch(error => {
            console.error('Error fetching project address', error);
        });
}

    ObjectByFieldAddress = {
        Billing_Address__CountryCode__s: 'Opportunity',
        Shipping_Address__CountryCode__s: 'Opportunity',
        Billing_Address__StateCode__s: 'Opportunity'
    };

    @track billingStateOptions = [];
    @track shippingStateOptions = [];
    @track billingCountryOptions = [];
    @track shippingCountryOptions = [];
    @track defaultCountryOptions = [];
    @track accShippAddsId = '';
    @track accShippAddsSource = '';
    getAllPicklistValues() {
        debugger;
        return getAllPickListValForAddress({ ObjectByField: this.ObjectByFieldAddress })
            .then(async (result) => {
                debugger;
                console.log(' result ===> ' + JSON.stringify(result));
                this.billingCountryOptions = (result['Billing_Address__CountryCode__s']);
                this.shippingCountryOptions = (result['Shipping_Address__CountryCode__s']);
                this.defaultCountryOptions = (result['Billing_Address__StateCode__s']);
                if (this.compoundBillAddr) {
                    const billing = this.compoundBillAddr;
                    this.billingStreet = billing.street || '';
                    this.billingCity = billing.city || '';
                    this.billingPostalCode = billing.postalCode || '';
                    this.billingCountryCode = this.billingCountryOptions.find(opt => opt.label === billing.country)?.value || '';
                    await this.getDependantPicklists('Billing_Address__CountryCode__s', 'Billing_Address__StateCode__s', 'billing');
                }

                if (this.selectedShipAddress) {
                    const shipping = this.selectedShipAddress.address || {};
                    this.accShippAddsId = this.selectedShipAddress.Id;
                    this.accShippAddsSource = this.selectedShipAddress.source || 'Account';
                    this.shippingStreet = shipping.street || '';
                    this.shippingCity = shipping.city || '';
                    this.shippingPostalCode = shipping.postalCode || '';

                    this.shippingCountryCode =
                        this.shippingCountryOptions.find(opt => opt.value === shipping.country || opt.label === shipping.country)?.value
                        || shipping.country
                        || '';
                    await this.getDependantPicklists('Shipping_Address__CountryCode__s', 'Shipping_Address__StateCode__s', 'shipping');

                    const countryLabelForState =
                        this.shippingCountryOptions.find(opt => opt.value === this.shippingCountryCode)?.label
                        || shipping.country;

                    this.shippingStateCode =
                        this.getStateLabel(this.shippingCountryCode, shipping.state) ||
                        this.getStateLabel(countryLabelForState, shipping.state) ||
                        shipping.state;

                    // === DEBUG START ===
                    console.log('=== SHIPPING DEBUG ===');
                    console.log('raw shipping object:', JSON.stringify(shipping));
                    console.log('shippingCountryOptions:', JSON.stringify(this.shippingCountryOptions));
                    console.log('resolved shippingCountryCode:', JSON.stringify(this.shippingCountryCode));
                    console.log('countryLabelForState:', JSON.stringify(countryLabelForState));
                    console.log('shippingStateOptions:', JSON.stringify(this.shippingStateOptions));
                    console.log('final shippingStateCode:', JSON.stringify(this.shippingStateCode));
                    // === DEBUG END ===
                    this.shippingAddressRenderKey++;
                }
            })
            .catch(error => {
                console.error('Error==>' + error);
            });
    }
    @track selectedType = 'Domestic';
    handleOppChange(event){
        debugger;
        this.selectedType = event.target.value;
    }
    @track shippingAddressRenderKey = 0;
    handleSave() {
        debugger;
        if(this.selectedType == null || this.selectedType == '' || this.divisionCodeValue==null || this.divisionCodeValue==''){
            const event = new ShowToastEvent({
                    title: 'Error!',
                    message: 'Fill all the required fields!!!',
                    variant: 'error',
                });
                this.dispatchEvent(event);
                return;
        }
        const billingStateValue = this.defaultCountryOptions.find(opt => opt.label === this.billingStateCode)?.value || this.billingStateCode;
        // const shippingStateValue = this.defaultCountryOptions.find(opt => opt.label === this.shippingStateCode)?.value || this.shippingStateCode;
        // const shippingStateValue = this.shippingStateOptions.find(opt => opt.label === this.shippingStateCode)?.value || this.shippingStateCode;
        const shippingStateValue = this.getStateCode(this.shippingCountryCode, this.shippingStateCode);
        var specificationOpp = null;
        if(this.convertedLead?.Specification_Opportunity__c && this.olis.length > 0) {
            specificationOpp = this.convertedLead?.Specification_Opportunity__c;
        }
        const fields = {
            RecordTypeId: this.opportunityRecordTypeId,
            Name: this.oppName,
            Opportunity__c: specificationOpp,
            StageName: this.showDiscovery == true ? 'Discovery' : 'Proposal Preparation',
            CloseDate: this.defaultCloseDate,
            AccountId: this.accountId,
            Project__c: this.selectedProjectId,
            Type: this.selectedType,
            Division_Code__c: this.divisionCodeValue,
            Billing_Address__Street__s: this.billingStreet,
            Billing_Address__City__s: this.billingCity,
            Billing_Address__StateCode__s: billingStateValue,
            Billing_Address__PostalCode__s: this.billingPostalCode,
            Billing_Address__CountryCode__s: this.billingCountryCode,
            Shipping_Address__Street__s: this.shippingStreet,
            Shipping_Address__City__s: this.shippingCity,
            Shipping_Address__StateCode__s: shippingStateValue,
            Shipping_Address__PostalCode__s: this.shippingPostalCode,
            Shipping_Address__CountryCode__s: this.shippingCountryCode,
            Visit__c :this.visitId,
            Account_Shipping_Address__c : this.shippingAddressId,

        };
       
        const recordInput = { apiName: OPPORTUNITY_OBJECT.objectApiName, fields };
        createRecord(recordInput)
            .then(opp => {
                console.log('Opportunity created:', opp.id);

                const navigateToOpp = () => {
                    this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: opp.id,
                            objectApiName: 'Opportunity',
                            actionName: 'view'
                        }
                    });
                };

                if (specificationOpp && this.olis.length > 0) {
                    createOlis({ olis: this.olis, oppId: opp.id })
                        .then(result => {
                            if (result === 'success') {
                                this.dispatchEvent(new CloseActionScreenEvent());
                                this.dispatchEvent(
                                    new ShowToastEvent({
                                        title: 'Success!',
                                        message: 'Opportunity created successfully.',
                                        variant: 'success',
                                    })
                                );
                                navigateToOpp();
                            } else {
                                console.log('Error ===>' + result);
                            }
                        })
                        .catch(error => {
                            console.error('Error while creating olis ===> ' + JSON.stringify(error));
                        });
                } else {
                    this.dispatchEvent(new CloseActionScreenEvent());
                    this.dispatchEvent(
                        new ShowToastEvent({
                            title: 'Success!',
                            message: 'Opportunity created successfully.',
                            variant: 'success',
                        })
                    );
                    navigateToOpp();
                }
            })
            .catch(error => {
                console.error('Error creating Opportunity:', error);
                const event = new ShowToastEvent({
                    title: 'Error!',
                    message: 'Failed  To Create Opportuntiy.',
                    variant: 'error',
                });
                this.dispatchEvent(event)
            });
    }
    handleNewAddress(){
        debugger;
        this.showAddNewAddress=true;
    }
    closeModal(){
        debugger;
        this.showAddNewAddress=false;
    }
    handleError(){
        const event = new ShowToastEvent({
                    title: 'Error!',
                    message: 'Failed to create Address',
                    variant: 'error',
                });
                this.dispatchEvent(event)
                this.showAddNewAddress=false;
    }
    handleSuccess(event){
        debugger;
        const newAddressId = event?.detail?.id;

        const toastEvent = new ShowToastEvent({
            title: 'Success!',
            message: 'Address created successfully.',
            variant: 'success',
        });
        this.dispatchEvent(toastEvent);
        this.showAddNewAddress = false;

        refreshApex(this.wiredAccountsResult).then(() => {
            if (newAddressId) {
                // select the newly created address instead of project address
                this.shipAddresses = this.shipAddresses.map(addr => ({
                    ...addr,
                    selected: addr.Id === newAddressId
                }));

                const combined = [...(this.compoundShipAddr || []), ...this.projectShipAddrs];
                const newSelected = combined.find(sa => sa.Id === newAddressId);
                if (newSelected) {
                    this.selectedShipAddress = newSelected;
                    this.accShippAddsId = newSelected.Id;
                    this.accShippAddsSource = newSelected.source || 'Account';
                    if (this.compoundBillAddr) {
                        this.isNextDisabled = false;
                    }
                }
            }
        });
    }
}