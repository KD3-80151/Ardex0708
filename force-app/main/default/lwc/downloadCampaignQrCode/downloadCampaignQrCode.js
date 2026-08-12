import { LightningElement, wire, track } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getQRCode from '@salesforce/apex/QRCodeDownloadController.getQRCode';

export default class DownloadCampaignQrCode extends NavigationMixin(LightningElement) {
    @track recordId;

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
            this.downloadQRCode();
        }
    }

    // Detect mobile / Salesforce mobile app container
    get isMobile() {
        const ua = navigator.userAgent || '';
        return /iPhone|iPad|iPod|Android|SalesforceMobileSDK/i.test(ua);
    }

    async downloadQRCode() {
        try {
            const result = await getQRCode({ recordId: this.recordId });

            if (this.isMobile) {
                // MOBILE: use Salesforce's native file preview screen.
                // This has a working built-in Download/Share button that the
                // Salesforce mobile app supports natively — blob/anchor
                // downloads don't work inside its embedded webview.
                this[NavigationMixin.Navigate]({
                    type: 'standard__namedPage',
                    attributes: {
                        pageName: 'filePreview'
                    },
                    state: {
                        selectedRecordId: result.contentDocumentId
                    }
                });

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'QR Code Ready',
                        message: 'Tap the download/share icon to save it.',
                        variant: 'success'
                    })
                );
            } else {
                // DESKTOP: blob download, unchanged
                const fileName = `${result.title}.${result.fileExtension}`;
                const byteChars = atob(result.versionData);
                const byteNumbers = new Array(byteChars.length);
                for (let i = 0; i < byteChars.length; i++) {
                    byteNumbers[i] = byteChars.charCodeAt(i);
                }
                const blob = new Blob([new Uint8Array(byteNumbers)], { type: 'image/png' });
                const url = window.URL.createObjectURL(blob);

                const link = document.createElement('a');
                link.href = url;
                link.download = fileName;
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);
                window.URL.revokeObjectURL(url);

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'QR Code downloaded successfully.',
                        variant: 'success'
                    })
                );
            }

            this.dispatchEvent(new CustomEvent('downloadcomplete', { detail: { success: true } }));

        } catch (error) {
            console.error('QR Download Error:', JSON.stringify(error));
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: error.body?.message || 'Failed to download QR Code.',
                    variant: 'error'
                })
            );
            this.dispatchEvent(new CustomEvent('downloadcomplete', { detail: { success: false } }));
        }
    }
}