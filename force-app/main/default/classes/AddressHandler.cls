public class AddressHandler {

   public static void generateShippingAddress(List<Address__c> records) {

        for (Address__c addr : records) {

            if (addr.Customer_SF_Reference_Id__c != null) {
                continue;
            }

            Datetime nowDT = System.now();

            String datePart =
                nowDT.year() + '-' +
                leftPad(String.valueOf(nowDT.month()), 2, '0') + '-' +
                leftPad(String.valueOf(nowDT.day()), 2, '0');

            String timePart =
                 leftPad(String.valueOf(nowDT.hour()), 2, '0') +
                 leftPad(String.valueOf(nowDT.minute()), 2, '0') +
                 leftPad(String.valueOf(nowDT.second()), 2, '0');

            String chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
            String randomLetters = '';

            for (Integer i = 0; i < 2; i++) {
                Integer idx = Math.mod(Math.abs(Crypto.getRandomInteger()), chars.length());
                randomLetters += chars.substring(idx, idx + 1);
            }

            Integer randomNum = Math.mod(Math.abs(Crypto.getRandomInteger()), 100);
            String randomDigits =  leftPad(String.valueOf(randomNum), 2, '0');

            addr.Customer_SF_Reference_Id__c =
                'SA-' + datePart + '-' + timePart + '-' + randomLetters + randomDigits;
        }
    }
    private static String leftPad(String input, Integer length, String padChar) {
    while (input.length() < length) {
        input = padChar + input;
    }
    return input;
}
}