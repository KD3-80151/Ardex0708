import { LightningElement, track, wire } from 'lwc';
import getProductFamilies from '@salesforce/apex/ProductFamilyConfigurationController.getProductFamilies';
import createProductFamilies from '@salesforce/apex/ProductFamilyConfigurationController.createProductFamilies';
import uploadImageAndUpdateRecord from '@salesforce/apex/ProductFamilyConfigurationController.uploadImageAndUpdateRecord';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ProductFamilyConfiguration extends LightningElement {
    @track productFamilies = [];
    @track isModalOpen = false;
    @track isUploadModalOpen = false;
    @track newRows = [{ id: 1, name: '', showDelete: false }];
    @track selectedImage;
    @track showSpinner = false;

    rowCounter = 1;
    selectedFamilyName = '';
    wiredResponse;

    @wire(getProductFamilies)
    wiredFamilies(result) {
        this.wiredResponse = result;
        const { data, error } = result;
        if (data) {
            this.productFamilies = data.map((item, index) => ({
                id: index + 1,
                name: item.Name,
                imageUrl: item.Image_URL__c
            }));
        } else if (error) {
            console.error('Error loading families:', error);
        }
    }

    openModal() {
        this.isModalOpen = true;
    }

    closeModal() {
        this.isModalOpen = false;
        this.rowCounter = 1;
        this.newRows = [{ id: 1, name: '', showDelete: false }];
    }

    addRow() {
        this.rowCounter++;
        this.newRows = this.newRows.map((row, idx) => ({
            ...row,
            showDelete: idx > 0
        }));
        this.newRows = [...this.newRows, { id: this.rowCounter, name: '', showDelete: true }];
    }

    deleteRow(event) {
        const index = event.currentTarget.dataset.index;
        if (this.newRows.length > 1) {
            this.newRows.splice(index, 1);
            this.newRows = [...this.newRows];
        }
    }

    handleInputChange(event) {
        const index = event.target.dataset.index;
        this.newRows[index].name = event.target.value;
    }

    handleSave() {
        const names = this.newRows.map(row => row.name.trim()).filter(name => name);
        createProductFamilies({ familyNames: names })
            .then(() => {
                this.showToast('Success', 'Records created', 'success');
                this.closeModal();
                setTimeout(() => refreshApex(this.wiredResponse), 500);
            })
            .catch(error => {
                console.error(error);
                this.showToast('Error', 'Creation failed', 'error');
            });
    }

    handleUploadClick(event) {
        this.selectedFamilyName = event.target.dataset.name;
        this.isUploadModalOpen = true;
    }

    closeUploadModal() {
        this.isUploadModalOpen = false;
        this.selectedImage = null;
    }

    handleImageChange(event) {
        this.selectedImage = event.target.files[0];
    }

    handleUploadImage() {
        if (!this.selectedImage || !this.selectedFamilyName) {
            this.showToast('Error', 'Select a file first', 'error');
            return;
        }

        const reader = new FileReader();
        reader.onload = () => {
            const base64 = reader.result.split(',')[1];
            this.showSpinner = true;
            uploadImageAndUpdateRecord({
                recordName: this.selectedFamilyName,
                ImageName: this.selectedImage.name,
                base64Data: base64
            })
                .then(() => {
                    this.showToast('Success', 'Uploaded', 'success');
                    this.closeUploadModal();
                    setTimeout(() => refreshApex(this.wiredResponse), 1000);
                })
                .catch(error => {
                    this.showToast('Error', error.body.message, 'error');
                })
                .finally(() => {
                    this.showSpinner = false;
                });
        };
        reader.readAsDataURL(this.selectedImage);
    }

    handleDrop(event) {
        event.preventDefault();
        const files = event.dataTransfer.files;
        if (files.length > 0) {
            this.selectedImage = files[0];
        }
    }

    handleDragOver(event) {
        event.preventDefault();
    }

    handleDragLeave(event) {
        event.preventDefault();
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}